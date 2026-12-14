const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const crypto = require("node:crypto");

initializeApp();
const db = getFirestore();
const BOSS_BOOTSTRAP_SECRET = defineSecret("BOSS_BOOTSTRAP_SECRET");
const COLORS = ["RED", "BLUE", "YELLOW", "GREEN"];
const OFFSETS = [0, 13, 26, 39];
const SAFE = new Set([0, 8, 13, 21, 26, 34, 39, 47]);
const ROOM_CODE = /^[A-Z0-9]{5,7}$/;

function requireUser(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in is required.");
  return request.auth.uid;
}
function cleanName(value) {
  if (typeof value !== "string") throw new HttpsError("invalid-argument", "Enter a player name.");
  const name = value.trim().replace(/[^\p{L}\p{N} _-]/gu, "").slice(0, 18);
  if (name.length < 2) throw new HttpsError("invalid-argument", "Name must be 2 to 18 characters.");
  return name;
}
function cleanCode(value) {
  const code = String(value || "").trim().toUpperCase();
  if (!ROOM_CODE.test(code)) throw new HttpsError("invalid-argument", "Invalid room code.");
  return code;
}
function cleanActionId(value) {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(value)) {
    throw new HttpsError("invalid-argument", "A valid unique actionId is required.");
  }
  return value;
}
function freshState() {
  return { turn: 0, dice: null, consecutiveSixes: 0, status: "waiting",
    players: [], tokens: Array.from({length:4}, () => [-1,-1,-1,-1]), winner: null,
    version: 1, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() };
}
function legalMoves(room, value) {
  if (value === 6 && room.consecutiveSixes >= 3) return [];
  return room.tokens[room.turn].map((p,i) => (p === -1 && value === 6) || (p >= 0 && p < 56 && p + value <= 56) ? i : -1).filter(i => i >= 0);
}
function capture(room, player, progress) {
  if (progress < 0 || progress > 50) return false;
  const cell = (OFFSETS[player] + progress) % 52;
  if (SAFE.has(cell)) return false;
  let hit = false;
  for (let p=0;p<4;p++) if (p !== player) {
    for (let t=0;t<4;t++) {
      const enemy = room.tokens[p][t];
      if (enemy >= 0 && enemy <= 50 && (OFFSETS[p] + enemy) % 52 === cell) {
        room.tokens[p][t] = -1; hit = true;
      }
    }
  }
  return hit;
}
function publicRoom(room) {
  return { code: room.code, status: room.status, players: room.players.map(p=>({uid:p.uid,name:p.name,seat:p.seat,online:p.online})),
    turn:room.turn,dice:room.dice,consecutiveSixes:room.consecutiveSixes,tokens:room.tokens,
    winner:room.winner,version:room.version };
}
async function loadRoom(code, tx) {
  const ref = db.collection("ludoRooms").doc(code);
  const snap = await tx.get(ref);
  if (!snap.exists) throw new HttpsError("not-found", "Room not found.");
  return {ref,room:snap.data()};
}
function seatOf(room, uid) { return room.players.findIndex(p=>p.uid===uid); }

exports.claimBossRole = onCall({secrets:[BOSS_BOOTSTRAP_SECRET], enforceAppCheck:true}, async request => {
  const uid = requireUser(request);
  const supplied = Buffer.from(String(request.data?.bootstrapSecret || ""), "utf8");
  const expected = Buffer.from(BOSS_BOOTSTRAP_SECRET.value() || "", "utf8");
  if (expected.length === 0 || supplied.length !== expected.length ||
      !crypto.timingSafeEqual(supplied, expected)) {
    throw new HttpsError("permission-denied", "Owner verification failed.");
  }
  const marker = db.collection("system").doc("bossOwner");
  await db.runTransaction(async tx => {
    const snap = await tx.get(marker);
    if (snap.exists && snap.data().uid !== uid) throw new HttpsError("already-exists", "Boss owner is already enrolled.");
    tx.set(marker,{uid,createdAt:FieldValue.serverTimestamp()},{merge:true});
  });
  const user = await getAuth().getUser(uid);
  await getAuth().setCustomUserClaims(uid, {
    ...(user.customClaims || {}),
    boss: true,
  });
  return {success:true};
});

exports.createRoom = onCall({enforceAppCheck:true}, async request => {
  const uid = requireUser(request);
  const name = cleanName(request.data?.name);
  for (let attempt=0;attempt<8;attempt++) {
    const code = crypto.randomBytes(3).toString("hex").toUpperCase();
    const ref = db.collection("ludoRooms").doc(code);
    try {
      await db.runTransaction(async tx => {
        const snap = await tx.get(ref);
        if (snap.exists) throw new HttpsError("already-exists","Retry room creation.");
        const room = freshState(); room.code=code;
        room.players=[{uid,name,seat:0,online:true}];
        tx.create(ref,room);
      });
      return {code,seat:0};
    } catch(e) { if (e.code !== "already-exists") throw e; }
  }
  throw new HttpsError("resource-exhausted","Could not allocate a room. Try again.");
});

exports.joinRoom = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request), name=cleanName(request.data?.name), code=cleanCode(request.data?.code);
  return db.runTransaction(async tx=>{
    const {ref,room}=await loadRoom(code,tx);
    const existing=seatOf(room,uid);
    if(existing>=0) { room.players[existing].online=true; room.players[existing].name=name; }
    else {
      if(room.status!=="waiting" || room.players.length>=4) throw new HttpsError("failed-precondition","Room is full or already started.");
      const seat=room.players.length; room.players.push({uid,name,seat,online:true});
    }
    if(room.players.length===4) room.status="playing";
    room.version++; room.updatedAt=FieldValue.serverTimestamp(); tx.set(ref,room);
    return {code,seat:seatOf(room,uid),state:publicRoom(room)};
  });
});

exports.getRoom = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request), code=cleanCode(request.data?.code);
  const snap=await db.collection("ludoRooms").doc(code).get();
  if(!snap.exists) throw new HttpsError("not-found","Room not found.");
  const room=snap.data();
  if(seatOf(room,uid)<0) throw new HttpsError("permission-denied","You are not a member of this room.");
  return {state:publicRoom(room),yourSeat:seatOf(room,uid)};
});

exports.rollDice = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request), code=cleanCode(request.data?.code), actionId=cleanActionId(request.data?.actionId);
  return db.runTransaction(async tx=>{
    const {ref,room}=await loadRoom(code,tx);
    const actionRef=ref.collection("actions").doc(actionId);
    const previous=await tx.get(actionRef);
    if(previous.exists) {
      const receipt=previous.data();
      if(receipt.uid!==uid || receipt.type!=="roll") throw new HttpsError("permission-denied","Action ID already used.");
      return receipt.result;
    }
    if(room.status!=="playing" || seatOf(room,uid)!==room.turn) throw new HttpsError("permission-denied","It is not your turn.");
    if(room.dice!==null) throw new HttpsError("failed-precondition","A roll is already pending.");
    const value=crypto.randomInt(1,7);
    room.consecutiveSixes=value===6?room.consecutiveSixes+1:0;
    room.dice=value;
    const moves=legalMoves(room,value);
    if(moves.length===0) {
      const penalty=value===6 && room.consecutiveSixes>=3;
      room.dice=null;
      if(penalty) {
        room.consecutiveSixes=0;
        room.turn=(room.turn+1)%4;
      } else if(value!==6) {
        room.turn=(room.turn+1)%4;
      }
    }
    room.version++; room.updatedAt=FieldValue.serverTimestamp(); tx.set(ref,room);
    const result={value,legalMoves:moves,state:publicRoom(room)};
    tx.create(actionRef,{uid,type:"roll",result,createdAt:FieldValue.serverTimestamp()});
    return result;
  });
});

exports.moveToken = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request), code=cleanCode(request.data?.code), token=request.data?.token, actionId=cleanActionId(request.data?.actionId);
  if(!Number.isInteger(token) || token<0 || token>3) throw new HttpsError("invalid-argument","Invalid token.");
  return db.runTransaction(async tx=>{
    const {ref,room}=await loadRoom(code,tx);
    const actionRef=ref.collection("actions").doc(actionId);
    const previous=await tx.get(actionRef);
    if(previous.exists) {
      const receipt=previous.data();
      if(receipt.uid!==uid || receipt.type!=="move") throw new HttpsError("permission-denied","Action ID already used.");
      return receipt.result;
    }
    if(room.status!=="playing" || seatOf(room,uid)!==room.turn) throw new HttpsError("permission-denied","It is not your turn.");
    if(!Number.isInteger(room.dice)) throw new HttpsError("failed-precondition","Roll the dice first.");
    const moves=legalMoves(room,room.dice);
    if(!moves.includes(token)) throw new HttpsError("failed-precondition","That move is not legal.");
    const player=room.turn, value=room.dice, old=room.tokens[player][token];
    const next=old===-1?0:old+value;
    room.tokens[player][token]=next;
    const captured=capture(room,player,next);
    const won=room.tokens[player].every(p=>p===56);
    room.dice=null;
    if(won) { room.status="finished"; room.winner=player; }
    else if(value!==6 && !captured && next!==56) room.turn=(room.turn+1)%4;
    if(room.consecutiveSixes>=3) room.consecutiveSixes=0;
    room.version++; room.updatedAt=FieldValue.serverTimestamp(); tx.set(ref,room);
    const result={captured,winner:won?player:null,state:publicRoom(room)};
    tx.create(actionRef,{uid,type:"move",result,createdAt:FieldValue.serverTimestamp()});
    return result;
  });
});

exports.setPlayerOnline = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request), code=cleanCode(request.data?.code), online=!!request.data?.online;
  return db.runTransaction(async tx=>{
    const {ref,room}=await loadRoom(code,tx), seat=seatOf(room,uid);
    if(seat<0) throw new HttpsError("permission-denied","Not a room member.");
    room.players[seat].online=online; room.version++; room.updatedAt=FieldValue.serverTimestamp(); tx.set(ref,room);
    return {state:publicRoom(room)};
  });
});

exports.bossRoomAction = onCall({enforceAppCheck:true}, async request => {
  const uid=requireUser(request);
  const claims=await getAuth().getUser(uid);
  if(claims.customClaims?.boss!==true) throw new HttpsError("permission-denied","Boss permission required.");
  const code=cleanCode(request.data?.code), action=request.data?.action;
  if(!["close","reset"].includes(action)) throw new HttpsError("invalid-argument","Unsupported Boss action.");
  return db.runTransaction(async tx=>{
    const {ref,room}=await loadRoom(code,tx);
    if(action==="close") room.status="closed";
    else { const players=room.players; Object.assign(room,freshState()); room.code=code; room.players=players; room.status=players.length===4?"playing":"waiting"; }
    room.version++; room.updatedAt=FieldValue.serverTimestamp(); tx.set(ref,room);
    return {state:publicRoom(room)};
  });
});
