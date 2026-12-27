"""Drives the release APK on an emulator: python3 uji.py <part>. Evidence goes to hasil/."""
import atexit, json, os, re, signal, subprocess, sys, time, urllib.request, xml.etree.ElementTree as ET

PKG = "io.github.ululazq.quranizer"
PART = sys.argv[1]
results = []
os.makedirs("hasil", exist_ok=True)


def adb(*a, timeout=60):
    r = subprocess.run(["adb", *a], capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
    return r.stdout + r.stderr


def sh(c): return adb("shell", c)


def shot(name):
    with open(f"hasil/{name}.png", "wb") as f:
        f.write(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True, timeout=60).stdout)


def check(name, ok, info=""):
    if isinstance(ok, ET.Element): ok = True  # an element without children is falsy
    results.append((bool(ok), name))
    print(("LULUS " if ok else "GAGAL ") + name + (f"  [{info}]" if info != "" else ""), flush=True)
    if not ok:
        shot("gagal-" + re.sub(r"\W+", "-", name)[:40])
    return ok


# --- screen -----------------------------------------------------------------

_device = None


def nodes():
    """`uiautomator dump` waits for a still screen, which a playing player never gives."""
    global _device
    for _ in range(5):
        try:
            if _device is None:
                import uiautomator2
                _device = uiautomator2.connect()
                _device.jsonrpc.setConfigurator({"waitForIdleTimeout": 0})
            found = list(ET.fromstring(_device.dump_hierarchy()).iter("node"))
            if len(found) > 6: return found
        except Exception as e:
            print("baca layar diulang:", type(e).__name__, str(e)[:120]); _device = None
        time.sleep(1)
    return []


def label(n): return "\n".join(filter(None, (n.get(k, "") for k in ("text", "content-desc", "tooltip", "tooltip-text", "hint"))))
def box(n): return list(map(int, re.findall(r"-?\d+", n.get("bounds"))))
def center(n):
    a = box(n)
    return (a[0] + a[2]) // 2, (a[1] + a[3]) // 2


def find(text, exact=False, tries=6, clickable=False):
    for i in range(tries):
        for n in nodes():
            v = label(n)
            if clickable and n.get("clickable") != "true": continue
            if (text in v.split("\n") if exact else text.lower() in v.lower()): return n
        time.sleep(.7)
    return None


def tap_node(n):
    x, y = center(n)
    sh(f"input tap {x} {y}")
    time.sleep(1)


def tap(text, **kw):
    n = find(text, **kw)
    if n is None:
        dump(f"tidak-ada-{text}")
        return check(f"tombol '{text}' ditemukan", False)
    tap_node(n)
    return True


def dump(name):
    with open(f"hasil/{re.sub(r'[^A-Za-z0-9]+', '-', name)}.txt", "w", encoding="utf8") as f:
        for n in nodes():
            f.write(f"{n.get('class')} klik={n.get('clickable')} {n.get('bounds')} {label(n)!r}\n")


ICONS = {
    "Putar": ["Putar", "Jeda"],
    "Teks ayat": ["Buka teks ayat", "Tutup teks ayat"],
    "Ulangi": ["Ulangi semua surah", "Ulangi surah ini", "Ulangi: mati"],
}


def icon(name):
    wanted = ICONS.get(name, [name])
    for _ in range(5):
        for n in nodes():
            if n.get("clickable") == "true" and any(w in label(n).split("\n") for w in wanted): return tap_node(n)
        time.sleep(.7)
    dump(f"ikon-{name}")
    check(f"ikon '{name}' ditemukan", False)


def back(): sh("input keyevent 4"); time.sleep(1)
def hide_keyboard():
    if "mInputShown=true" in sh("dumpsys input_method"): back()


def launch():
    out = sh(f"am start -W -n {PKG}/.MainActivity")
    time.sleep(3)
    m = re.search(r"TotalTime: (\d+)", out)
    return int(m.group(1)) if m else None


def restart(): sh(f"am force-stop {PKG}"); time.sleep(1); return launch()


def search(text):
    n = next((n for n in nodes() if n.get("class") == "android.widget.EditText"), None)
    if n is None: return check("kolom cari ditemukan", False)
    tap_node(n)
    sh("input keyevent KEYCODE_MOVE_END " + "KEYCODE_DEL " * 20)
    sh(f"input text '{text}'")
    time.sleep(1)
    hide_keyboard()


def open_surah(name):
    search(name)
    for _ in range(4):
        for n in nodes():
            lines = label(n).split("\n")
            if name in lines and any("ayat" in l for l in lines): return tap_node(n)
        time.sleep(1)
    dump(f"surah-{name}")
    check(f"kartu {name} ditemukan", False)


# --- playback ---------------------------------------------------------------

def session():
    """(state, seconds, title) as the system's media controls see it."""
    out = sh("cat /proc/uptime; dumpsys media_session")
    up = float(out.split()[0]) * 1000
    for block in re.split(r"\n    (?=\S)", out):
        if f"package={PKG}" not in block: continue
        s = re.search(r"state=(?:\w+\()?(\d+)\)?, position=(-?\d+).*?speed=([\d.]+), updated=(\d+)", block)
        if not s:
            s = re.search(r"state=\w+\((\d+)\), position=(-?\d+).*?speed=([\d.]+), updated=(\d+)", block)
        t = re.search(r"description=(.*)", block)
        if not s: continue
        state, pos, speed, updated = int(s.group(1)), int(s.group(2)), float(s.group(3)), int(s.group(4))
        if state == 3: pos += (up - updated) * speed
        return state, pos / 1000, (t.group(1).split(", ")[0].strip() if t else "")
    return 0, 0, ""


def wait(cond, sec):
    end = time.time() + sec
    while True:
        s = session()
        if cond(s): return s
        if time.time() > end: return None
        time.sleep(1)


def playing(title, sec=45, name=None):
    s = wait(lambda s: s[0] == 3 and s[2] == title and s[1] > 1, sec)
    return check(name or f"{title} diputar", s, s or session())


def advances(name, sec=5):
    a = session(); time.sleep(sec); b = session()
    return check(name, b[0] == 3 and (b[2] != a[2] or b[1] - a[1] > sec * .6), f"{a} -> {b}")


def screen_on():
    sh("input keyevent 224"); time.sleep(1)
    sh("wm dismiss-keyguard"); time.sleep(1)


def crashes(): return [l for l in adb("logcat", "-d", "-b", "crash").splitlines() if PKG in l]


# --- recorded sound ---------------------------------------------------------

class Recorder:
    def __enter__(self):
        self.log = open("hasil/scrcpy.txt", "w")
        self.p = subprocess.Popen(["scrcpy/scrcpy", "--no-video", "--no-window", "--no-playback", "--no-control", "--audio-source=output",
                                   "--audio-codec=flac", "--record=rekam.flac"], stdout=self.log, stderr=subprocess.STDOUT)
        time.sleep(6)
        self.t0 = time.time()
        return self

    def __exit__(self, *_):
        self.p.send_signal(signal.SIGINT)
        try: self.p.wait(15)
        except subprocess.TimeoutExpired: self.p.kill()
        self.log.close()


def levels(path, step=.25):
    import array, math
    rate = 22050  # night insects sing far above what 8 kHz can hold
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(rate), "-f", "s16le", "-"], capture_output=True).stdout
    a = array.array("h"); a.frombytes(raw[:len(raw) // 2 * 2])
    n = int(rate * step) * 2
    return [20 * math.log10(max(1, math.sqrt(sum(v * v for v in a[i:i + n]) / n)) / 32768) for i in range(0, len(a) - n, n)]


# --- parts ------------------------------------------------------------------

def dasar():
    ms = launch()
    check("aplikasi terbuka", find("Al-Quran Digital"), f"{ms} ms")
    shot("01-beranda"); dump("beranda")
    check("daftar surah tampil", find("Al-Fatihah"))
    tap("Ganti", exact=True); time.sleep(2); shot("02-qari")
    check("daftar qari tampil", find("Terakhir dipakai") and find("Abdelbari"))
    back()
    check("panel qari tertutup", find("Terakhir dipakai", tries=1) is None)
    search("ikhlas"); shot("03-cari")
    n = find("Al-Ikhlas")
    check("pencarian menemukan Al-Ikhlas", n is not None)
    check("pencarian menyaring surah lain", find("Al-Fatihah", tries=1) is None)
    icon("Tambah ke favorit")
    tap("Favorit", exact=True); shot("04-favorit")
    check("tab favorit terbuka", find("Surah Favorit"))
    check("favorit tersimpan", find("Al-Ikhlas"))
    restart()
    tap("Favorit", exact=True); shot("05-favorit-setelah-buka-ulang")
    check("favorit tetap ada setelah app ditutup", find("Al-Ikhlas"))
    tap("Pengaturan"); shot("06-pengaturan")
    for t in ("Putar di latar belakang", "Sleep timer", "Video latar pemutar", "Bersihkan cache", "Tentang aplikasi"):
        check(f"pengaturan: {t}", find(t, tries=2))
    tap("Bersihkan cache"); shot("07-cache")
    print("mulai dingin (ms):", [restart() for _ in range(3)])


def tampilan():
    launch()
    open_surah("Al-Mulk"); playing("Al-Mulk"); time.sleep(3); shot("01-pemutar"); dump("pemutar")
    icon("Volume dan suara alam"); time.sleep(1); shot("02-mixer"); dump("mixer")
    for i, s in enumerate(("Hujan", "Ombak", "Angin", "Burung", "Malam", "Perapian", "Sungai", "Air terjun", "Tenda", "Katak", "Derau")):
        if find(s, tries=2) is None: icon("Volume dan suara alam")
        tap(s, clickable=True); back(); time.sleep(4); shot(f"03-{s}")
        icon("Volume dan suara alam")
    back()
    icon("Daftar surah"); time.sleep(1); shot("04-daftar"); back()
    icon("Teks ayat"); time.sleep(2); shot("05-ayat")
    sh("settings put system accelerometer_rotation 0; settings put system user_rotation 1"); time.sleep(4); shot("06-lanskap-ayat")
    icon("Teks ayat"); shot("07-lanskap-pemutar"); back(); hide_keyboard(); time.sleep(1); shot("08-lanskap-beranda")
    check("tetap main setelah layar diputar", session()[0] == 3, session())
    sh("settings put system user_rotation 0"); time.sleep(3)
    sh("settings put system font_scale 2.0"); time.sleep(4); shot("09-huruf-besar")
    check("app bertahan saat huruf diperbesar", find("Al-Mulk"))
    sh("settings put system font_scale 1.0")


def putar():
    launch()
    open_surah("Al-Ikhlas"); playing("Al-Ikhlas"); shot("01-ikhlas")
    s = wait(lambda s: s[2] != "Al-Ikhlas", 90)
    check("lanjut sendiri ke Al-Falaq", s and s[2] == "Al-Falaq", s)
    time.sleep(2); shot("02-falaq")
    check("judul di layar ikut berubah", find("Al-Falaq"))
    icon("Putar"); time.sleep(1)
    check("jeda", session()[0] == 2, session())
    icon("Putar"); time.sleep(2)
    check("lanjut setelah jeda", session()[0] == 3, session())
    icon("Surah berikutnya"); playing("An-Nas", name="tombol berikutnya")
    s = wait(lambda s: s[2] != "An-Nas", 120)
    check("setelah An-Nas kembali ke Al-Fatihah", s and s[2] == "Al-Fatihah", s)
    icon("Surah sebelumnya"); playing("An-Nas", name="tombol sebelumnya")
    icon("Ulangi"); shot("03-ulangi-satu")
    end = time.time() + 150; last = 0; loops = 0; titles = set()
    while time.time() < end and loops < 2:
        s = session(); titles.add(s[2])
        if s[1] < last - 5: loops += 1
        last = s[1]; time.sleep(1)
    check("ulangi satu surah berputar dua kali", loops == 2 and titles == {"An-Nas"}, f"{loops} {titles}")
    icon("Ulangi"); shot("04-ulangi-mati")
    s = wait(lambda s: s[0] != 3, 120)
    time.sleep(3); s = session(); shot("05-selesai")
    check("ulangi mati: berhenti di akhir An-Nas", s[0] != 3 and s[2] == "An-Nas", s)
    icon("Putar"); playing("An-Nas", name="bisa diputar lagi setelah selesai")
    back(); time.sleep(1); shot("05b-pemutar-ditutup")
    check("keyboard tidak muncul lagi setelah pemutar ditutup", "mInputShown=true" not in sh("dumpsys input_method"))
    hide_keyboard()
    tap("Ganti", exact=True); time.sleep(1)
    cards = [n for n in nodes() if "Hafs •" in label(n) and "Mishary" not in label(n)]
    if check("ada qari lain", cards):
        name = label(cards[0]).split("\n")[0]
        tap_node(cards[0]); time.sleep(6); shot("06-ganti-qari")
        d = sh("dumpsys media_session")
        check("ganti qari saat memutar", name in d and session()[0] == 3, name)
        check("panel tertutup dan beranda menampilkan qari baru", find("Terakhir dipakai", tries=1) is None and find("Ganti", exact=True) and find(name), name)
    open_surah("Al-Kausar"); playing("Al-Kausar", name="Al-Kausar diputar dengan qari baru")
    icon("Acak: mati"); shot("07-acak")
    def swipe(left):
        before = session()[2]
        sh(f"input swipe {900 if left else 180} 700 {180 if left else 900} 700 150")
        s = wait(lambda s: s[0] == 3 and s[2] != before, 45) or session()
        time.sleep(1); return s[2]
    a = swipe(True); shot("08-geser-acak"); b = swipe(True); c = swipe(False); d = swipe(False)
    check("geser saat acak: bukan surah sebelah", (a, b) != ("Al-Kafirun", "An-Nasr") and len({"Al-Kausar", a, b}) == 3, (a, b))
    check("geser balik kembali ke surah tadi", (c, d) == (a, "Al-Kausar"), (c, d))
    icon("Surah berikutnya"); s = wait(lambda s: s[2] != "Al-Kausar", 45)
    check("tombol berikutnya searah dengan geseran", s and s[2] == a, (s, a))


def latar():
    launch()
    open_surah("Al-Kausar"); playing("Al-Kausar")
    sh("input keyevent 3"); time.sleep(1)
    advances("tetap main setelah tombol Home")
    n = sh("dumpsys notification --noredact").split("Snoozed notifications")[0]
    check("notifikasi pemutaran ada", f"pkg={PKG}" in n)
    fg = sh(f"dumpsys activity services {PKG}")
    check("layanan latar depan berjalan", "isForeground=true" in fg)
    sh("cmd statusbar expand-notifications"); time.sleep(2); shot("01-notifikasi"); sh("cmd statusbar collapse")
    sh("dumpsys battery unplug; input keyevent 223"); time.sleep(2)
    print(sh("dumpsys deviceidle force-idle").strip())
    seen = []; end = time.time() + 240; stalls = 0
    while time.time() < end:
        s = session()
        if not seen or seen[-1] != s[2]: seen.append(s[2])
        stalls += s[0] != 3
        time.sleep(3)
    check("4 menit layar mati dan tidur dalam: surah terus berganti", len(seen) >= 4 and stalls <= 3, f"{seen}, jeda {stalls}")
    order = ["Al-Kausar", "Al-Kafirun", "An-Nasr", "Al-Lahab", "Al-Ikhlas", "Al-Falaq", "An-Nas", "Al-Fatihah"]
    check("urutan surah benar", seen == order[:len(seen)] or "Al-Fatihah" in seen, seen)
    sh("cmd media_session dispatch pause"); time.sleep(2)
    a = session(); check("jeda dari tombol media", a[0] == 2, a)
    sh("cmd media_session dispatch play"); time.sleep(3)
    check("putar dari tombol media", session()[0] == 3, session())
    sh("cmd media_session dispatch next"); s = wait(lambda s: s[0] == 3 and s[2] != a[2] and s[1] > 1, 30)
    check("berikutnya dari tombol media", s, f"{a} -> {s}")
    sh("cmd media_session dispatch previous"); s = wait(lambda s: s[0] == 3 and s[2] == a[2] and s[1] > 1, 30)
    check("sebelumnya dari tombol media", s, s or session())
    sh("dumpsys deviceidle unforce; dumpsys battery reset"); screen_on(); shot("02-layar-nyala")
    now = session()[2]
    launch(); shot("03-kembali")
    check("layar app sesuai surah yang main", find(now), now)
    back(); hide_keyboard(); tap("Pengaturan"); tap("Putar di latar belakang"); shot("04-latar-mati")
    sh("input keyevent 3"); time.sleep(3)
    check("berhenti di latar bila pengaturannya dimatikan", session()[0] != 3, session())


def ayat():
    req = urllib.request.Request("https://www.mp3quran.net/api/v3/ayat_timing?surah=67&read=123", headers={"User-Agent": "Mozilla/5.0"})
    start = {t["ayah"]: t["start_time"] / 1000 for t in json.load(urllib.request.urlopen(req, timeout=30))}
    launch()
    open_surah("Al-Mulk"); playing("Al-Mulk")
    for k in (2, 3):
        # Sampled around the switch: the screen must change when the reciter does.
        wait(lambda s: s[1] > start[k] - 4, 60)
        before = seen = None
        while session()[1] < start[k] + 6:
            a = session()[1]
            if any(f"Ayat {k} dari 30" in label(n) for n in nodes()): seen = session()[1]; break
            before = a
        ok = seen is not None and before is not None and before < start[k] + 1 and seen > start[k] - .5
        check(f"ayat {k} tampil sendiri tepat waktu", ok, f"mulai {start[k]:.1f}, belum tampil {before}, tampil {seen}")
        shot(f"00-ayat-{k}-langsung")
    dump("langsung")
    icon("Teks ayat"); time.sleep(3); shot("01-teks"); dump("teks")
    check("teks ayat tampil", find("Ayat 3"))
    shot("02-teks-mengikuti")
    target = next((n for n in reversed(nodes()) if re.search(r"\bAyat ([4567])\b", label(n)) and n.get("clickable") == "true"), None)
    if check("ayat bisa diketuk", target is not None):
        k = int(re.search(r"\bAyat (\d+)\b", label(target)).group(1))
        tap_node(target); time.sleep(2); s = session()
        check(f"ketuk ayat {k} melompat ke waktunya", s[0] == 3 and -1 < s[1] - start[k] < 8, f"posisi {s[1]:.1f}, ayat mulai {start[k]:.1f}")
        time.sleep(1); shot("03-setelah-ketuk")
    sh("input swipe 540 1500 540 600 200"); time.sleep(1); shot("04-digulir")
    check("tombol Ikuti bacaan muncul", find("Ikuti bacaan"))
    tap("Ikuti bacaan"); shot("05-ikuti")
    time.sleep(11)
    before = session()[1]
    restart(); shot("06-buka-lagi")
    check("surah terakhir diingat", find("Al-Mulk"))
    icon("Putar")
    s = wait(lambda s: s[0] == 3, 40); time.sleep(2); s = session()
    check("lanjut dari posisi terakhir", s[0] == 3 and before - 15 < s[1] < before + 20, f"sebelum {before:.0f}, sesudah {s[1]:.0f}")
    open_surah("Al-Mulk"); time.sleep(3)
    def shown():
        return next((int(m.group(1)) for n in nodes() for m in [re.search(r"Ayat (\d+) dari 30", label(n))] if m), None)
    old = shown()
    tap("Mishary Alafasi", clickable=True); tap("Populer", exact=True); time.sleep(1); shot("07-pilih-qari")
    cards = [n for n in nodes() if "Hafs •" in label(n) and "Mishary" not in label(n)]
    if check("ada qari populer lain", cards):
        name = label(cards[0]).split("\n")[0]
        tap_node(cards[0]); wait(lambda s: s[0] == 3, 30); time.sleep(4); new = shown(); shot("08-qari-baru")
        ok = old is not None and new is not None and old <= new <= old + 1
        check("ganti qari di pemutar lanjut dari ayat yang sama", ok and find(name) and session()[0] == 3, f"{name}: ayat {old} -> {new}, {session()}")


def luring():
    def net(on): sh(f"cmd connectivity airplane-mode {'disable' if on else 'enable'}"); time.sleep(10 if on else 4)
    net(False)
    launch()
    check("terbuka tanpa internet", find("Al-Fatihah"))
    open_surah("Al-Ikhlas"); err = find("Audio gagal dimuat", tries=30); shot("01-gagal")
    check("pesan gagal tampil", err)
    icon("Teks ayat"); time.sleep(2); shot("02-teks-luring")
    check("teks ayat terbaca tanpa internet", find("Ayat 1"))
    net(True)
    tap("Coba lagi", exact=True); playing("Al-Ikhlas", name="Coba lagi berhasil setelah online"); shot("03-pulih")
    check("pesan gagal hilang", find("Audio gagal dimuat", tries=1) is None)
    back(); hide_keyboard()
    open_surah("Al-Baqarah"); playing("Al-Baqarah"); time.sleep(10)
    net(False)
    s = wait(lambda s: s[0] != 3, 420); print("putus di tengah:", s, session()); time.sleep(5); shot("04-putus-di-tengah")
    if s:
        # The media session keeps the position of its last event, so read the screen.
        shown = max(l for n in nodes() for l in label(n).split("\n") if re.fullmatch(r"\d\d:\d\d", l))
        kept = int(shown[:2]) * 60 + int(shown[3:])
        err = find("Audio gagal dimuat", tries=60)
        check("putus di tengah memberi pesan", err); shot("05-pesan-putus")
        net(True); tap("Coba lagi", exact=True)
        s = wait(lambda s: s[0] == 3 and s[2] == "Al-Baqarah", 45); time.sleep(2); s = session()
        check("lanjut dari posisi putus", s[0] == 3 and abs(s[1] - kept) < 20, f"{kept:.0f} -> {s[1]:.0f}")
    else:
        net(True)


DURATION = {"Hujan": ("rain", 98.9), "Ombak": ("ocean", 96.7), "Angin": ("wind", 71.4), "Burung": ("birds", 113.1),
            "Malam": ("night", 170.5), "Perapian": ("fireplace", 123.4),
            "Sungai": ("river", 62), "Air terjun": ("waterfall", 42), "Tenda": ("tent", 120), "Katak": ("pond", 92), "Derau": ("noise", 40)}


def suara(names, screen_off):
    """Recitation muted, so the recording holds only the ambient loop."""
    launch()
    open_surah("Al-Baqarah"); playing("Al-Baqarah")
    icon("Volume dan suara alam"); time.sleep(1)
    slider = next((n for n in nodes() if n.get("class") == "android.widget.SeekBar"), None)
    if slider is None: dump("slider"); return check("slider tilawah ditemukan", False)
    a = box(slider); y = (a[1] + a[3]) // 2
    sh(f"input swipe {(a[0] + a[2]) // 2} {y} 60 {y} 800"); time.sleep(1); shot("01-volume")
    check("volume tilawah 0%", find("0%", exact=True))
    with Recorder() as r:
        # Android keeps a volume per output, so set it once the recorder is the output.
        sh("input keyevent " + "KEYCODE_VOLUME_UP " * 15); time.sleep(4)
        marks = []
        for name in names:
            if screen_off and marks:
                screen_on(); launch()
            if find(name, tries=2) is None: icon("Volume dan suara alam")
            tap(name, clickable=True); t = time.time() - r.t0
            shot(f"02-{name}")
            sh("input keyevent 4"); time.sleep(5); shot(f"03-{name}-video")
            if screen_off: sh("input keyevent 223")
            file, length = DURATION[name]
            hold = length * 2 + 20
            time.sleep(hold)
            marks.append((name, t, hold))
            check(f"{name}: tilawah masih berjalan", session()[0] == 3, session())
        if screen_off: screen_on()
    os.system("ls -l rekam.flac; cat hasil/scrcpy.txt")
    db = levels("rekam.flac")
    os.system("ffmpeg -v error -i rekam.flac -b:a 96k hasil/rekaman.mp3")
    json.dump({"tanda": marks, "db": [round(v, 1) for v in db]}, open("hasil/tingkat.json", "w"))
    for name, t, hold in marks:
        file, length = DURATION[name]
        src = levels(f"assets/audio/backsounds/{file}.m4a")
        part = db[int((t + 8) * 4):int((t + hold - 6) * 4)]
        if not check(f"{name}: rekaman ada isinya", len(part) > hold * 3): continue
        # Lay the recording over the repeating source; a gap at a loop seam is a dip the source lacks.
        period = int((length - 2) * 4)  # 2 s crossfade
        def diffs(shift): return [v - src[(i + shift) % period] for i, v in enumerate(part)]
        def spread(shift):
            d = sorted(diffs(shift)); return sum(abs(v - d[len(d) // 2]) for v in d)
        shift = min(range(period), key=spread)
        d = diffs(shift)
        level = sorted(d)[len(d) // 2]
        gap = longest = 0
        for i, v in enumerate(part):
            # The loop drifts by up to half a second, so compare with the quietest nearby moment.
            quiet = min(src[(i + shift + k) % period] for k in range(-2, 3))
            gap = gap + 1 if v < quiet + level - 6 else 0
            longest = max(longest, gap)
        check(f"{name}: bersambung tanpa putus selama {hold:.0f} detik (dua putaran)", longest <= 1,
              f"{level:.1f} dB dari sumber, terburuk {min(d):.1f}, putus terlama {longest * .25:.2f} dtk")
        check(f"{name}: kenyaringan sesuai slider 50%", -10 < level < -3, f"{level:.1f} dB")


def timer():
    launch()
    open_surah("Al-Baqarah"); playing("Al-Baqarah"); back(); hide_keyboard()
    tap("Pengaturan"); tap("Sleep timer"); tap("15 menit"); t = time.time(); shot("01-timer")
    tap("Selesai"); shot("02-aktif")
    check("sisa waktu tampil", find("Berhenti dalam"))
    sh("dumpsys battery unplug; input keyevent 223"); time.sleep(2); sh("dumpsys deviceidle force-idle")
    s = None
    while time.time() - t < 17 * 60:
        s = session()
        if s[0] != 3: break
        time.sleep(5)
    m = (time.time() - t) / 60
    check("berhenti tepat di menit ke-15 dengan layar mati", s and s[0] != 3 and 14.8 < m < 15.5, f"{m:.1f} menit, {s}")


# --- run --------------------------------------------------------------------

out = adb("install", "app.apk", timeout=240)
if not check("APK terpasang", "Success" in out, out.strip()[-80:]): sys.exit(1)
sh("settings put global window_animation_scale 1"); screen_on()
adb("logcat", "-c")
atexit.register(lambda: open("hasil/logcat.txt", "w", encoding="utf8").write(adb("logcat", "-d", timeout=120)))
try:
    {"dasar": dasar, "tampilan": tampilan, "putar": putar, "latar": latar, "ayat": ayat, "luring": luring, "timer": timer,
     "suara1": lambda: suara(["Hujan", "Ombak"], False), "suara2": lambda: suara(["Angin", "Burung"], True),
     "suara3": lambda: suara(["Malam", "Perapian"], True),
     "suara4": lambda: suara(["Sungai", "Air terjun", "Derau"], True), "suara5": lambda: suara(["Tenda", "Katak"], True)}[PART]()
except Exception as e:
    import traceback; traceback.print_exc()
    check(f"skrip selesai ({type(e).__name__})", False)
shot("99-akhir")
c = crashes(); check("tidak ada crash", not c, c[:3] or "")
check("tidak macet (ANR)", f"ANR in {PKG}" not in adb("logcat", "-d", timeout=120))
bad = [n for ok, n in results if not ok]
print(f"\n{PART}: {len(results) - len(bad)} dari {len(results)} lulus", *(f"\n  GAGAL {b}" for b in bad))
sys.exit(bool(bad))
