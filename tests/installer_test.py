"""Presses the buttons of drover.exe against an imitation of Discord's folder and checks the files.

  python installer_test.py <folder with the package> <dllhost x64> <dllhost x86>

dllhost.exe stands in for Discord's executables. The folder is found through LOCALAPPDATA.
"""
import ctypes
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import time
from ctypes import wintypes

user32 = ctypes.WinDLL('user32', use_last_error=True)
user32.SendMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPVOID]
user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
ENUM_PROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
WM_SETTEXT, WM_COMMAND, BM_CLICK, IDOK = 0x0C, 0x111, 0xF5, 1


def text_of(hwnd):
    buf = ctypes.create_unicode_buffer(2000)
    user32.GetWindowTextW(hwnd, buf, 2000)
    return buf.value


def class_of(hwnd):
    buf = ctypes.create_unicode_buffer(200)
    user32.GetClassNameW(hwnd, buf, 200)
    return buf.value


def windows(pid):
    found = []

    def add(hwnd, _):
        owner = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
        if owner.value == pid and user32.IsWindowVisible(hwnd):
            found.append(hwnd)
        return True
    user32.EnumWindows(ENUM_PROC(add), 0)
    return found


def children(hwnd):
    found = []
    user32.EnumChildWindows(hwnd, ENUM_PROC(lambda h, _: found.append(h) or True), 0)
    return found


def top_of(hwnd):
    rect = wintypes.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(rect))
    return rect.top


def wait_for(what, get, seconds=30):
    end = time.time() + seconds
    while time.time() < end:
        if result := get():
            return result
        time.sleep(0.2)
    raise SystemExit(f'no {what}')


class Installer:
    def __init__(self, folder, env):
        self.process = subprocess.Popen([os.path.join(folder, 'drover.exe')], env=env)
        self.form = wait_for('window', lambda: next(
            (w for w in windows(self.process.pid) if any(text_of(c) == 'Install' for c in children(w))), None))

    def control(self, caption):
        return next(c for c in children(self.form) if text_of(c) == caption)

    def edits(self):
        return sorted((c for c in children(self.form) if class_of(c).lower() == 'edit'), key=top_of)

    def press(self, caption):
        """Presses a button that answers with a message box, closes the box and returns its text."""
        user32.PostMessageW(self.control(caption), BM_CLICK, 0, 0)
        box = wait_for('message box', lambda: next(
            (w for w in windows(self.process.pid) if class_of(w) == '#32770'), None))
        time.sleep(0.5)
        message = ' '.join(filter(None, map(text_of, children(box))))
        user32.PostMessageW(box, WM_COMMAND, IDOK, 0)
        wait_for('end of the message box', lambda: not user32.IsWindow(box))
        return message


def machine(path):
    with open(path, 'rb') as f:
        data = f.read(4096)
    pe, = struct.unpack_from('<I', data, 0x3C)
    return {0x8664: 'x64', 0x14C: 'x86'}[struct.unpack_from('<H', data, pe + 4)[0]]


def tree(root):
    return {os.path.relpath(os.path.join(d, f), root).replace('\\', '/') for d, _, files in os.walk(root) for f in files}


def read(*path):
    with open(os.path.join(*path), 'rb') as f:
        return f.read()


def main():
    package, exe64, exe32 = map(os.path.abspath, sys.argv[1:])
    failed = False

    def check(condition, what):
        nonlocal failed
        print('PASS' if condition else 'FAIL', what, flush=True)
        failed |= not condition

    local = tempfile.mkdtemp()
    for name, original, other in (('Discord', exe64, exe32), ('DiscordCanary', exe32, exe64)):
        root = os.path.join(local, name)
        for folder in ('app-1.0', 'app-2.0', 'phoenix-3.0', 'phoenix-4.0'):
            os.makedirs(os.path.join(root, folder))
        shutil.copy(original, os.path.join(root, name + '.exe'))
        shutil.copy(original, os.path.join(root, 'app-1.0', name + '.exe'))
        shutil.copy(other, os.path.join(root, 'app-2.0', name + '.exe'))
        open(os.path.join(root, 'phoenix-4.0', 'CoreMessaging.dll'), 'w').close()  # not ours
    before = tree(local)
    # Left by v0.11 of the fork
    for file in ('CoreMessaging.dll', 'drover.ini', 'drover-packet.bin', 'version.x64.dll', 'version.x86.dll'):
        open(os.path.join(local, 'Discord', 'phoenix-3.0', file), 'w').close()

    installer = Installer(package, dict(os.environ, LOCALAPPDATA=local))
    try:
        user32.SendMessageW(installer.control('SOCKS5'), BM_CLICK, 0, None)
        for edit, value in zip(installer.edits(), ('127.0.0.1', '1080')):
            user32.SendMessageW(edit, WM_SETTEXT, 0, ctypes.c_wchar_p(value))
        user32.SendMessageW(installer.control('Voice and video through the proxy (UDP)'), BM_CLICK, 0, None)

        for attempt in ('install', 'install over it'):
            message = installer.press('Install')
            check('Installation complete' in message, f'{attempt}: {message}')
            for name, arch, original in (('Discord', 'x64', exe64), ('DiscordCanary', 'x86', exe32)):
                root = os.path.join(local, name)
                shim = read(package, f'drover-launcher.{arch}.bin')
                check(read(root, name + '.exe') == shim, f'{name}: the launcher is in place')
                check(read(root, 'drover-launcher.bin') == shim, f'{name}: so is its backup')
                check(read(root, 'Discord_orig.exe') == read(original), f"{name}: Discord's own launcher is kept")
                for folder in ('.', 'app-1.0', 'app-2.0'):
                    exe = 'Discord_orig.exe' if folder == '.' else name + '.exe'
                    check(machine(os.path.join(root, folder, 'version.dll')) == machine(os.path.join(root, folder, exe)),
                          f'{name}/{folder}: the DLL has the right bitness')
                    ini = read(root, folder, 'drover.ini').split()
                    check(b'socks5://127.0.0.1:1080' in ini and ini[-3:] == [b'proxy-udp', b'=', b'1'],
                          f'{name}/{folder}: drover.ini')
                check({'version.x64.dll', 'version.x86.dll'} <= set(os.listdir(root)), f'{name}: both DLLs in the root')
                check(os.listdir(os.path.join(root, 'phoenix-3.0')) == [], f'{name}: nothing old in phoenix-*')
                check(os.listdir(os.path.join(root, 'phoenix-4.0')) == ['CoreMessaging.dll'],
                      f"{name}: a file of somebody else's stays")

        message = installer.press('Uninstall')
        check('Uninstallation complete' in message, f'uninstall: {message}')
        check(tree(local) == before, f'the folders are as before: {sorted(tree(local) ^ before)}')
        check(read(local, 'Discord', 'Discord.exe') == read(exe64), 'Discord.exe is the original again')
        check(read(local, 'DiscordCanary', 'DiscordCanary.exe') == read(exe32), 'DiscordCanary.exe is the original again')
    finally:
        installer.process.kill()
    sys.exit(failed)


if __name__ == '__main__':
    main()
