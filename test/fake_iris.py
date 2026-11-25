"""가짜 Iris 서버로 bot.py를 시험한다 (VM 없이 로컬에서).

Iris와 같은 모양으로 GET /config, GET /ws(WebSocket), POST /reply 를 흉내 낸다.
WebSocket으로 시나리오 메시지를 보내고, 봇이 /reply로 보낸 답을 기대값과 비교한다.
  사용법: python fake_iris.py <port> <bot.py 경로>
"""
import asyncio
import json
import os
import subprocess
import sys

from aiohttp import web

BOT_ID = 999
PORT = int(sys.argv[1])
BOT_PY = sys.argv[2]


def event(msg, sender, user_id, origin="MSG", room="테스트방", chat_id=123, log_id=1):
    """Iris가 /ws로 보내는 메시지 모양 (README의 msg/room/sender/json 필드)."""
    return {
        "msg": msg, "room": room, "sender": sender,
        "json": {
            "id": str(log_id), "chat_id": str(chat_id), "user_id": str(user_id),
            "type": "1", "message": msg, "attachment": "{}",
            "v": json.dumps({"origin": origin}),
        },
    }


SCENARIO = [
    (event("!핑", "철수", 456, log_id=1),            None),   # 없어진 명령 → 무시
    (event("! 안녕 반가워", "영희", 457, log_id=2),   {"room": "123", "data": "영희님: 안녕 반가워"}),
    (event("그냥 대화", "철수", 456, log_id=3),        None),   # 접두사 없음 → 무시
    (event("! 안녕", "봇", BOT_ID, log_id=4),          None),   # 봇 자신의 메시지 → 무시
    (event("!설정", "철수", 456, log_id=9),            None),   # 주인이 아닌 사람의 !설정 → 무시
    (event("! 오늘 뭐 먹지", "철수", 456, log_id=5),   {"room": "123", "data": "철수님: 오늘 뭐 먹지"}),  # "! <질문>" → 봇 호출
    (event("!중요", "철수", 456, log_id=7),           None),   # 붙여 쓴 모르는 말 → 무시
    (event("! ?", "철수", 456, log_id=8),             None),   # 글자 없음 → 무시
    # 입장: 보낸 사람은 초대한 사람(철수), 들어온 사람은 members 에 있다
    (event(json.dumps({"inviter": {"userId": 456, "nickName": "철수"},
                       "members": [{"userId": 458, "nickName": "민수"}], "feedType": 1}),
           "철수", 456, origin="NEWMEM", log_id=6),     {"room": "123", "data": "민수님 어서 오세요!"}),
    (event(json.dumps({"inviter": {"userId": 456, "nickName": "철수"},
                       "members": [{"userId": BOT_ID, "nickName": "봇"}], "feedType": 1}),
           "철수", 456, origin="NEWMEM", log_id=10),    None),   # 봇 자신이 초대됨 → 인사 안 함
]

replies = []
connected = asyncio.Event()


async def config(_):
    return web.json_response({"bot_id": BOT_ID})


async def reply(request):
    replies.append(await request.json())
    return web.json_response({"success": True})


async def ws_handler(request):
    ws = web.WebSocketResponse()
    await ws.prepare(request)
    connected.set()
    await asyncio.sleep(0.5)          # 봇이 /config로 bot_id를 받아 갈 시간
    for ev, _ in SCENARIO:
        await ws.send_str(json.dumps(ev, ensure_ascii=False))
        await asyncio.sleep(0.2)
    await asyncio.sleep(2)
    await ws.close()
    return ws


async def main():
    app = web.Application()
    app.add_routes([web.get("/config", config), web.get("/ws", ws_handler), web.post("/reply", reply)])
    runner = web.AppRunner(app)
    await runner.setup()
    await web.TCPSite(runner, "127.0.0.1", PORT).start()

    env = dict(os.environ, IRIS_URL=f"127.0.0.1:{PORT}", PYTHONUNBUFFERED="1")
    bot = subprocess.Popen([sys.executable, BOT_PY], env=env, cwd=os.getcwd())
    try:
        await asyncio.wait_for(connected.wait(), timeout=15)
        await asyncio.sleep(0.5 + 0.2 * len(SCENARIO) + 2.5)
    finally:
        bot.terminate()
        bot.wait(timeout=5)
        await runner.cleanup()

    expected = [exp for _, exp in SCENARIO if exp is not None]
    got = [{"room": r["room"], "data": r["data"]} for r in replies]
    print("\n봇이 보낸 답:")
    for r in replies:
        print("  ", json.dumps(r, ensure_ascii=False))
    ok = sorted(map(json.dumps, got)) == sorted(map(json.dumps, expected))
    print("\n결과:", "통과" if ok else f"실패 (기대 {expected})")
    sys.exit(0 if ok else 1)


asyncio.run(main())
