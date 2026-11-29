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


def _wait(label: str, timeout: float = 6, exact: bool = True) -> dict | None:
    """화면에 label 이 나타날 때까지 기다린다."""
    end = time.time() + timeout
    while time.time() < end:
        n = _find(label, exact)
        if n:
            return n
        time.sleep(0.5)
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
    """채팅방 나가기: 방 열기 → ☰ → '채팅방 나가기' → 팝업 '나가기'. (성공 여부, 설명)

    디버깅에서 배운 것:
    - 방을 막 열었을 때 ☰를 누르면 가끔 무시된다 → 메뉴('채팅방 설정')가 보일 때까지 다시 누른다.
    - '채팅방 나가기'는 항상 메뉴 맨 아래. 스크롤 도중 화면 가장자리에 걸리면 눌러도 안 먹는다 → 끝까지 내린 뒤 누른다.
    - 확인 팝업: "채팅방을 나가시겠어요?" [취소] [나가기]
    """
    try:
        open_room(chat_id, bot_id)
        for _ in range(4):
            menu = _wait("메뉴 더보기", 5)
            if not menu:
                return False, "채팅방 메뉴 버튼을 못 찾음"
            time.sleep(0.8)
            _tap(menu)
            if _wait("채팅방 설정", 3):
                break
        else:
            return False, "채팅방 메뉴가 열리지 않음"

        # '채팅방 나가기'는 항상 메뉴 맨 아래에 있다 → 끝까지 내린 뒤 누른다.
        # (중간에 멈춘 상태에서 화면 아래 가장자리에 걸린 버튼은 눌러도 안 먹었다)
        for _ in range(4):
            _adb("shell", "input", "swipe", "360", "1000", "360", "200", "150")
            time.sleep(0.4)
        time.sleep(1)
        leave = _wait("채팅방 나가기", 3)
        if not leave:
            return False, "'채팅방 나가기'를 못 찾음"
        _tap(leave)

        if not _wait("채팅방을 나가시겠어요?", 4, exact=False):
            return False, "확인 팝업이 뜨지 않음"
        confirm = _find("나가기")  # 팝업의 [나가기] (메뉴의 '채팅방 나가기'와 글자가 다름)
        if not confirm:
            return False, "확인 팝업의 '나가기' 버튼을 못 찾음"
        _tap(confirm)
        time.sleep(2)
        return True, "나감"
    except Exception as e:
        return False, f"{type(e).__name__}: {e}"
    finally:
        back_to_list()


def confirm_send(timeout: float = 4) -> bool:
    """이미지 공유 뒤 뜨는 확인 팝업("사진 화질이 원본으로…" [취소] [전송하기])이 있으면 [전송하기]를 누른다."""
    n = _wait("전송하기", timeout)
    if not n:
        return False
    _tap(n)
    time.sleep(1.5)
    return True
