"""Redroid 안 카카오톡 화면을 adb로 조작한다 (API가 없는 기능용: 채팅방 나가기 등).

화면 글자(text·content-desc)를 uiautomator로 찾아서 누른다. 카카오톡 화면이 바뀌면 깨질 수 있다.
"""
import re
import subprocess
import time

ADB = ["adb", "-s", "127.0.0.1:5555"]
PKG = "com.kakao.talk"


def _adb(*args: str, timeout: int = 15) -> str:
    return subprocess.run([*ADB, *args], capture_output=True, text=True, timeout=timeout).stdout


def _nodes() -> list[dict]:
    """지금 화면의 노드 목록 (text, desc, 중심 좌표)."""
    _adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    xml = _adb("shell", "cat", "/sdcard/ui.xml")
    out = []
    for m in re.finditer(r"<node [^>]*>", xml):
        n = m.group(0)
        g = lambda k: (re.search(k + r'="([^"]*)"', n) or [None, ""])[1]
        b = [int(v) for v in re.findall(r"\d+", g("bounds"))]
        if len(b) == 4:
            out.append({"text": g("text"), "desc": g("content-desc"),
                        "x": (b[0] + b[2]) // 2, "y": (b[1] + b[3]) // 2})
    return out


def _find(label: str, exact: bool = True) -> dict | None:
    for n in _nodes():
        for v in (n["text"], n["desc"]):
            if v and (v == label if exact else label in v):
                return n
    return None


def _tap(n: dict) -> None:
    _adb("shell", "input", "tap", str(n["x"]), str(n["y"]))


def open_room(chat_id: int, bot_id: int) -> None:
    """채팅방을 바로 연다 (알림을 눌렀을 때 쓰는 카카오톡 내부 화면을 root로 호출)."""
    _adb("shell", f"su root am start -n {PKG}/.notification.NotificationGatewayActivity "
                  f"-a com.kakao.talk.notification.action.CHAT_ROOM "
                  f"--el chat_id {int(chat_id)} --el recipient_id {int(bot_id)} --ez from_push false")
    time.sleep(2.5)


def back_to_list() -> None:
    for _ in range(3):
        _adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(0.6)
    _adb("shell", "am", "start", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER",
         "-n", f"{PKG}/.activity.SplashActivity")


def leave_room(chat_id: int, bot_id: int) -> tuple[bool, str]:
    """채팅방 나가기: 방 열기 → ☰ → '채팅방 나가기' → 확인 '나가기'. (성공 여부, 설명)"""
    try:
        open_room(chat_id, bot_id)
        menu = _find("메뉴 더보기")
        if not menu:
            return False, "채팅방 메뉴 버튼을 못 찾음"
        _tap(menu)
        time.sleep(1.5)
        leave = None
        for _ in range(4):  # 메뉴 맨 아래에 있으니 내려 가며 찾는다
            leave = _find("채팅방 나가기")
            if leave:
                break
            _adb("shell", "input", "swipe", "360", "1000", "360", "300", "300")
            time.sleep(0.8)
        if not leave:
            return False, "'채팅방 나가기'를 못 찾음"
        _tap(leave)
        time.sleep(1.5)
        confirm = _find("나가기")  # 확인 팝업의 버튼
        if not confirm:
            return False, "확인 팝업의 '나가기' 버튼을 못 찾음"
        _tap(confirm)
        time.sleep(2)
        return True, "나감"
    except Exception as e:
        return False, f"{type(e).__name__}: {e}"
    finally:
        back_to_list()
