"""One real journey through Geyzr, as a person goes it on this computer.

It rents the smallest box, works in it, and deletes it. Every step checks what came back.
Needs GEYZR_TOKEN (read, rent; with a small daily limit). Use: journey.py PATH_TO_GEYZR"""
import filecmp, hashlib, json, os, pathlib, secrets, socket, subprocess, sys, tempfile, time, urllib.request

G = sys.argv[1]
tmp = pathlib.Path(tempfile.mkdtemp(prefix="geyzr journey "))  # with a space on purpose
env = dict(os.environ, GEYZR_HOME=str(tmp / "home"))
failed, box = [], ""


def run(*args, ok=0, seconds=90, stdin=None):
    t = time.time()
    try:
        r = subprocess.run([G, *args], env=env, capture_output=True, timeout=seconds, input=stdin or b"")
        code, out, err = r.returncode, r.stdout.decode("utf8", "replace"), r.stderr.decode("utf8", "replace")
    except subprocess.TimeoutExpired as e:
        code, out, err = "no end", (e.stdout or b"").decode("utf8", "replace"), (e.stderr or b"").decode("utf8", "replace")
    shown = " ".join(a if len(a) < 60 else a[:57] + "..." for a in args)
    print(f"{time.time() - t:5.1f}s  {code!s:>6}  geyzr {shown}", flush=True)
    if ok is not None and code != ok:
        print("        " + (out[-500:] + err[-700:]).strip().replace("\n", "\n        "), flush=True)
        raise AssertionError(f"geyzr {shown}: {code}")
    return out, err, code


def step(name, f):
    try:
        f()
    except Exception as e:  # the next steps still tell something
        failed.append(f"{name}: {str(e)[:300]}")
        print(f"FAILED  {name}: {str(e)[:300]}", flush=True)


def same(got, want, what):
    if got != want:
        raise AssertionError(f"{what}: got {got!r}, want {want!r}")


def ssh(cmd, **k):
    return run("ssh", box, "--", cmd, **k)


def state(want, seconds=90):
    end = time.time() + seconds
    while True:
        s = next((r["state"] for r in json.loads(run("ps", "--all", "--json")[0])["rentals"] if r["id"] == box), "not listed")
        if s == want:
            return
        if time.time() > end:
            raise AssertionError(f"state {s}, not {want}")
        time.sleep(2)


def words():
    out, _, _ = ssh("echo one; echo two >&2; printf 'ünï → ok'")
    same(out.replace("\r\n", "\n"), "one\nünï → ok", "what the box printed")


def exits():
    ssh("exit 7", ok=7)


def piped():
    data = secrets.token_bytes(300_000)
    out, _, _ = run("ssh", box, "--", "sha256sum", stdin=data)
    same(out.split()[0], hashlib.sha256(data).hexdigest(), "bytes through a pipe")


def copies():
    d = tmp / "a folder"
    (d / "deep").mkdir(parents=True)
    (d / "b.bin").write_bytes(secrets.token_bytes(2_000_000))
    (d / "deep" / "näme 1.txt").write_text("hello\n", encoding="utf8", newline="\n")
    run("scp", "-r", box, str(d), ":/root/there")
    back = tmp / "back"
    run("scp", "-r", box, ":/root/there", str(back))
    for f in ("b.bin", "deep/näme 1.txt"):
        if not filecmp.cmp(d / f, back / f, shallow=False):
            raise AssertionError(f + " came back different")


def forwards():
    ssh("""cat > /root/s.pl <<'X'
use IO::Socket::INET; $SIG{PIPE} = 'IGNORE';
my $s = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => 8123, Listen => 5, ReuseAddr => 1) or die $!;
while (my $c = $s->accept) { sysread $c, my $b, 4096; syswrite $c, "HTTP/1.0 200 OK\\r\\nContent-Length: 13\\r\\n\\r\\nfrom the box\\n"; close $c }
X
nohup perl /root/s.pl >/root/s.log 2>&1 </dev/null &
sleep 1; cat /root/s.log""")
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    p = subprocess.Popen([G, "forward", box, f"{port}:8123"], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    try:
        for _ in range(40):
            try:
                got = urllib.request.urlopen(f"http://127.0.0.1:{port}/", timeout=5).read().decode().strip()
                break
            except OSError as e:
                got = str(e)
                time.sleep(.5)
        same(got, "from the box", "page through the forwarded port")
    finally:
        p.terminate()
        p.wait(10)


OPEN = "timeout 5 bash -c '</dev/tcp/1.1.1.1/443' 2>/dev/null && echo open || echo closed"


def firewall():
    same(ssh(OPEN)[0].strip(), "open", "before the rule")
    run("firewall", box, "--out", "block")
    time.sleep(3)
    same(ssh(OPEN)[0].strip(), "closed", "with the rule")
    run("firewall", box, "--open")
    time.sleep(3)
    same(ssh(OPEN)[0].strip(), "open", "after the rule")


def off_and_on():
    ssh("echo kept > /root/kept; sync")
    run("off", box, "--hours", "1", "--yes")
    state("off")
    run("on", box)
    state("ready")
    same(ssh("cat /root/kept")[0].strip(), "kept", "the file after off and on")


def backup():
    f = tmp / "box.backup"
    run("backup", "make", box, str(f), seconds=240)
    run("backup", "check", str(f))
    ssh("rm /root/kept")
    run("backup", "restore", box, str(f), "--yes", seconds=240)
    same(ssh("cat /root/kept")[0].strip(), "kept", "the file after the backup came back")


def limits():
    run("limits", box, "--auto-stop", "20m")
    run("limits", box, "--max-spend", "0.009")


print(sys.platform, "|", run("version")[0].strip())
run("gpus", "--kind", "mini")
try:
    out, _, _ = run("rent", "mini", "--auto-stop", "15m", "--max-spend", "0.01", "--wait", "--yes", "--json", seconds=150)
    box = json.loads(out)["rental"]["id"]
    for f in (words, exits, piped, copies, forwards, firewall, off_and_on, backup, limits):
        step(f.__name__, f)
    step("logs", lambda: run("logs", box))
finally:
    if box:
        step("stop", lambda: run("stop", box, "--yes"))
        step("gone", lambda: state("ended"))
        step("no way in afterwards", lambda: (_ for _ in ()).throw(AssertionError("still open")) if ssh("true", ok=None)[2] == 0 else None)
print("\nAll steps passed." if not failed else "\nFailed:\n" + "\n".join(failed))
sys.exit(bool(failed))
