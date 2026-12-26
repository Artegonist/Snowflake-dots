import json
import math
import os
import signal
import socket
import subprocess
import sys
import threading
import time
from collections import deque

from pointer import BTN_LEFT, BTN_RIGHT, Pointer

SHELL = ["qs", "-c", "snowflake", "ipc", "call"]
ACTIONS = {
    "volume_up": SHELL + ["osd", "incVolume", "5"],
    "volume_down": SHELL + ["osd", "incVolume", "-5"],
    "mute": SHELL + ["osd", "muteToggle"],
    "play_pause": ["playerctl", "play-pause"],
    "hub": SHELL + ["hub", "toggle"],
    "next_workspace": ["hyprctl", "dispatch", "workspace", "r+1"],
    "prev_workspace": ["hyprctl", "dispatch", "workspace", "r-1"],
}
HELD = {
    "Thumb_Up": ("volume_up", 0.3, 0.35),
    "Thumb_Down": ("volume_down", 0.3, 0.35),
    "Closed_Fist": ("mute", 0.5, None),
    "Victory": ("play_pause", 0.4, None),
    "Pointing_Up": ("hub", 0.5, None),
}
GRACE = 0.35
SWIPE_TIME = 0.9
SWIPE_DISTANCE = 0.18
PINCH_STILL = 0.5
PINCH_ON = 0.28
CLICK_ON = 0.42
CLICK_OFF = 0.52
PINCH_OFF = 0.55
PINCH_OPEN = 3
MOVE_LOST = 0.9
RELEASE_BACK = 0.25
PINCH_LOST = 0.3
PINCH_MARGIN = 0.05
DRAG_TIME = 0.6
CURSOR_SPAN = 0.35
CURSOR_CUTOFF = 1.2
CURSOR_BETA = 8.0
CURSOR_FOLLOW = 0.35
FINGERS = ((8, 6), (12, 10), (16, 14), (20, 18))


def classify(marks, aspect):
    points = [(mark.x * aspect, mark.y) for mark in marks]
    wrist = points[0]
    palm = math.dist(wrist, points[9])
    if palm <= 0:
        return None
    reach = [math.dist(wrist, points[tip]) / max(math.dist(wrist, points[pip]), 1e-6) for tip, pip in FINGERS]
    up = [value > 1.15 for value in reach]
    down = [value < 1.0 for value in reach]
    if all(up):
        return "Open_Palm"
    if up[0] and up[1] and down[2] and down[3]:
        return "Victory"
    if up[0] and all(down[1:]):
        return "Pointing_Up" if points[8][1] < points[5][1] - 0.5 * palm else None
    if not all(down):
        return None
    if math.dist(points[4], points[5]) > 0.6 * palm:
        dx = points[4][0] - points[2][0]
        dy = points[4][1] - points[2][1]
        if abs(dy) > abs(dx) and abs(dy) > 0.4 * palm:
            return "Thumb_Up" if dy < 0 else "Thumb_Down"
        return None
    return "Closed_Fist"


def pinches(marks, world, aspect):
    points = [(mark.x * aspect, mark.y) for mark in marks]
    solid = [(mark.x, mark.y, mark.z) for mark in world]
    palm = math.dist(points[0], points[9])
    size = math.dist(solid[0], solid[9])
    if palm <= 0 or size <= 0:
        return {}, set()
    ratios = {
        finger: max(math.dist(points[4], points[tip]) / palm, math.dist(solid[4], solid[tip]) / size)
        for finger, tip in (("index", 8), ("middle", 12), ("ring", 16))
    }
    up = [math.dist(points[0], points[tip]) > 1.05 * math.dist(points[0], points[pip]) for tip, pip in FINGERS]
    allowed = set()
    if math.dist(points[0], points[8]) >= 1.1 * palm:
        allowed.add("index")
    if up[0] and (up[2] or up[3]):
        allowed.add("middle")
    if up[1] and up[3]:
        allowed.add("ring")
    return ratios, allowed


def hypr(command):
    base = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hypr", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""))
    try:
        with socket.socket(socket.AF_UNIX) as link:
            link.settimeout(0.2)
            link.connect(os.path.join(base, ".socket.sock"))
            link.sendall(command.encode())
            chunks = []
            while chunk := link.recv(8192):
                chunks.append(chunk)
            return b"".join(chunks).decode()
    except OSError:
        return ""


def desktop():
    try:
        boxes = []
        for screen in json.loads(hypr("j/monitors")):
            width, height = screen["width"] / screen["scale"], screen["height"] / screen["scale"]
            if screen.get("transform", 0) % 2:
                width, height = height, width
            boxes.append((screen["x"], screen["y"], screen["x"] + width, screen["y"] + height))
        return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    except (ValueError, KeyError):
        return None


class Smooth:
    def __init__(self):
        self.value = None
        self.speed = (0.0, 0.0)
        self.time = 0.0

    def reset(self):
        self.value = None

    def __call__(self, point, now):
        if self.value is None:
            self.value, self.speed, self.time = point, (0.0, 0.0), now
            return point
        step = max(now - self.time, 0.001)
        self.time = now

        def alpha(cutoff):
            return 1.0 / (1.0 + 1.0 / (2 * math.pi * cutoff * step))

        a = alpha(1.0)
        self.speed = tuple(s + a * ((p - v) / step - s) for p, v, s in zip(point, self.value, self.speed))
        b = alpha(CURSOR_CUTOFF + CURSOR_BETA * math.hypot(*self.speed))
        self.value = tuple(v + b * (p - v) for p, v in zip(point, self.value))
        return self.value


class Glide:
    def __init__(self, device):
        self.device = device
        self.lock = threading.Lock()
        self.area = self.current = self.target = self.sent = None
        threading.Thread(target=self.loop, daemon=True).start()

    def start(self, area, spot):
        with self.lock:
            self.area, self.current, self.target, self.sent = area, spot, spot, None

    def aim(self, spot):
        with self.lock:
            self.target = spot

    def snap(self, spot):
        with self.lock:
            self.current = self.target = spot
        self.step()

    def stop(self):
        with self.lock:
            self.area = None

    def step(self):
        with self.lock:
            if not self.area:
                return
            self.current = tuple(c + (t - c) * CURSOR_FOLLOW for c, t in zip(self.current, self.target))
            left, top, right, bottom = self.area
            spot = (round(self.current[0] - left), round(self.current[1] - top))
            if spot != self.sent:
                self.sent = spot
                self.device.move(spot[0], spot[1], round(right - left), round(bottom - top))

    def loop(self):
        while True:
            try:
                self.step()
            except OSError:
                self.stop()
            time.sleep(1 / 90)


class Cursor:
    def __init__(self, device, glide):
        self.device = device
        self.glide = glide
        self.smooth = Smooth()
        self.state = "idle"
        self.finger = None
        self.since = 0.0
        self.seen = 0.0
        self.count = 0
        self.last = None

    @property
    def busy(self):
        return self.state != "idle"

    def update(self, ratios, allowed, point, now):
        speed = None
        if point and self.last:
            speed = math.dist(point, self.last[0]) / max(now - self.last[1], 0.001)
        self.last = (point, now) if point else None
        if self.state == "idle":
            if speed is None or speed > PINCH_STILL:
                return None
            clicks = [(ratios[f], f) for f in allowed if f != "index" and ratios[f] < min(CLICK_ON, ratios["index"])]
            finger = None
            if clicks:
                finger = min(clicks)[1]
            elif "index" in allowed and ratios["index"] < PINCH_ON and ratios["index"] <= min(ratios.values()) + PINCH_MARGIN:
                finger = "index"
            if finger:
                log(f"press {finger} {ratios[finger]:.2f}")
                self.state, self.finger = "press", finger
                self.since, self.seen, self.count = now, now, 1
            return None
        ratio = ratios.get(self.finger)
        closed = ratio is not None and ratio < (PINCH_OFF if self.finger == "index" else CLICK_OFF)
        if closed:
            self.seen = now
            self.count += 1
        opened = ratio is not None and not closed
        lost = ratio is None and now - self.seen > PINCH_LOST
        if self.state == "press":
            if speed is not None and speed > PINCH_STILL and self.count < 3:
                self.state = "idle"
            elif opened:
                self.state = "idle"
                if self.count >= 2 and self.finger != "index":
                    left = self.finger == "middle"
                    self.device.click(BTN_LEFT if left else BTN_RIGHT)
                    return "click_left" if left else "click_right"
            elif lost:
                self.state = "idle"
            elif closed and self.finger == "index" and self.count >= 3:
                return self.begin("move", point, now)
            elif closed and self.finger == "middle" and now - self.since >= DRAG_TIME:
                return self.begin("drag", point, now)
        elif ratio is None:
            self.gap = True
            if now - self.seen > MOVE_LOST:
                log("released: hand lost")
                self.release()
        elif opened:
            self.rose = self.rose or now
            self.open += 1
            if self.open >= PINCH_OPEN:
                log(f"released: fingers {ratio:.2f}")
                self.release()
        elif closed:
            self.open = 0
            self.rose = None
            if self.gap:
                self.gap = False
                self.smooth.reset()
                self.hand = self.smooth(point, now)
            self.move(point, now)
            return "drag" if self.state == "drag" else "cursor"
        return None

    def begin(self, state, point, now):
        area = desktop()
        try:
            spot = tuple(float(v) for v in hypr("cursorpos").split(","))
        except ValueError:
            spot = ()
        if not area or len(spot) != 2:
            self.state = "idle"
            return None
        self.state = state
        self.open = 0
        self.gap = False
        self.smooth.reset()
        self.hand = self.smooth(point, now)
        self.spot = spot
        self.area = area
        self.rose = None
        self.trail = deque([(now, spot)], maxlen=40)
        self.glide.start(area, spot)
        if state == "drag":
            self.device.super_key(True)
            time.sleep(0.03)
            self.device.button(BTN_LEFT, True)
            return "drag"
        return "cursor"

    def move(self, point, now):
        left, top, right, bottom = self.area
        gain = (right - left) / CURSOR_SPAN
        hand = self.smooth(point, now)
        x = min(max(self.spot[0] + (hand[0] - self.hand[0]) * gain, left), right - 1)
        y = min(max(self.spot[1] + (hand[1] - self.hand[1]) * gain, top), bottom - 1)
        self.hand, self.spot = hand, (x, y)
        self.trail.append((now, self.spot))
        self.glide.aim(self.spot)

    def release(self):
        dragging = self.state == "drag"
        self.state = "idle"
        if self.rose:
            before = [spot for moment, spot in self.trail if moment <= self.rose - RELEASE_BACK]
            self.glide.snap(before[-1] if before else self.trail[0][1])
        self.glide.stop()
        if dragging:
            self.device.button(BTN_LEFT, False)
            self.device.super_key(False)


class Engine:
    def __init__(self):
        self.name = None
        self.since = 0.0
        self.seen = 0.0
        self.last = None
        self.palm = -1.0
        self.path = deque()
        self.quiet_until = 0.0

    def update(self, name, x, now):
        if name == "Open_Palm":
            self.palm = now
        if name == "Open_Palm" or (name not in HELD and x is not None and now - self.palm < SWIPE_TIME):
            self.name = None
            return self.swipe(x, now)
        if name not in HELD:
            if now - self.seen > GRACE:
                self.name = None
            return None
        self.path.clear()
        self.palm = -1.0
        if name != self.name or now - self.seen > GRACE:
            self.name, self.since, self.last = name, now, None
        self.seen = now
        action, hold, repeat = HELD[name]
        if now < self.quiet_until or now - self.since < hold:
            return None
        if self.last is None or (repeat and now - self.last >= repeat):
            self.last = now
            return action
        return None

    def swipe(self, x, now):
        if now < self.quiet_until:
            return None
        self.path.append((now, x))
        while self.path and now - self.path[0][0] > SWIPE_TIME:
            self.path.popleft()
        if len(self.path) < 2:
            return None
        delta = x - self.path[0][1]
        if abs(delta) < SWIPE_DISTANCE:
            return None
        self.path.clear()
        self.palm = -1.0
        self.quiet_until = now + 1.0
        return "next_workspace" if delta > 0 else "prev_workspace"


def log(text):
    print(time.strftime("%H:%M:%S"), text, file=sys.stderr, flush=True)


def send(**data):
    try:
        print(json.dumps(data), flush=True)
    except (BrokenPipeError, OSError):
        sys.exit(0)


def locked():
    return subprocess.run(["pgrep", "-x", "hyprlock"], stdout=subprocess.DEVNULL).returncode == 0


class Stream:
    def __init__(self, capture):
        self.capture = capture
        self.ready = threading.Condition()
        self.frame = None
        self.number = 0
        self.alive = True
        self.broken = False
        self.thread = threading.Thread(target=self.loop, daemon=True)
        self.thread.start()

    def loop(self):
        failures = 0
        while self.alive and failures <= 30:
            ok, frame = self.capture.read()
            if not ok:
                failures += 1
                time.sleep(0.1)
                continue
            failures = 0
            with self.ready:
                self.frame = frame
                self.number += 1
                self.ready.notify()
        self.broken = self.alive
        self.capture.release()

    def latest(self, seen):
        with self.ready:
            self.ready.wait_for(lambda: self.number != seen, 0.2)
            return self.number, self.frame if self.number != seen else None

    def close(self):
        self.alive = False
        self.thread.join(2.0)


def run(model, held):
    import cv2
    import mediapipe as mp
    from mediapipe.tasks.python import BaseOptions, vision

    options = vision.GestureRecognizerOptions(
        base_options=BaseOptions(model_asset_path=model),
        running_mode=vision.RunningMode.VIDEO,
        num_hands=1,
        min_hand_detection_confidence=0.3,
        min_hand_presence_confidence=0.3,
        min_tracking_confidence=0.3,
    )
    recognizer = vision.GestureRecognizer.create_from_options(options)
    engine = Engine()
    try:
        device = Pointer()
    except OSError as error:
        log(f"pointer unavailable: {error}")
        device = None
    cursor = Cursor(device, Glide(device)) if device else None
    held.append(cursor)
    pinching = False
    told = traced = 0.0
    parent = os.getppid()
    start = time.monotonic()
    seen = checked = processed = 0.0
    stream = None
    number = 0
    spent = 0.0
    frames = hands = 0
    reported = start
    shown = None
    paused = False

    while os.getppid() == parent:
        now = time.monotonic()
        if now - checked >= 1.0:
            checked = now
            paused = locked()
            if paused and cursor:
                cursor.release()
            if paused and stream is not None:
                stream.close()
                stream = None
                send(status="locked")
        if paused:
            time.sleep(0.5)
            continue
        if stream is None:
            camera = cv2.VideoCapture(int(os.environ.get("SNOWFLAKE_CAMERA", "0")), cv2.CAP_V4L2)
            if not camera.isOpened():
                return 4
            camera.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
            camera.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
            camera.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
            camera.set(cv2.CAP_PROP_BUFFERSIZE, 1)
            stream, number = Stream(camera), 0
            send(status="ready")
            log("camera opened")
        if stream.broken:
            return 4
        if now - seen >= 3.0:
            time.sleep(max(0.0, processed + 0.1 - now))
        number, frame = stream.latest(number)
        if frame is None:
            continue
        now = processed = time.monotonic()
        rgb = cv2.cvtColor(cv2.flip(frame, 1), cv2.COLOR_BGR2RGB)
        image = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
        result = recognizer.recognize_for_video(image, int((now - start) * 1000))
        spent += time.monotonic() - now
        name = x = point = None
        ratios, allowed = {}, set()
        if result.hand_landmarks:
            seen = now
            x = result.hand_landmarks[0][9].x
            aspect = frame.shape[1] / frame.shape[0]
            marks = result.hand_landmarks[0]
            name = classify(marks, aspect)
            ratios, allowed = pinches(marks, result.hand_world_landmarks[0], aspect)
            point = tuple(sum(values) / 5 for values in zip(*((marks[i].x, marks[i].y / aspect) for i in (0, 5, 9, 13, 17))))
        frames += 1
        hands += x is not None
        if name != shown:
            shown = name
            if name:
                log(f"gesture {name}")
        if now - reported >= 3.0:
            reported = now
            log(f"frames={frames} hands={hands} brightness={frame.mean():.0f} ms={1000 * spent / frames:.0f}")
            frames = hands = 0
            spent = 0.0
        if cursor and cursor.busy and now - traced >= 0.5:
            traced = now
            log(f"pinch {cursor.finger} {round(ratios[cursor.finger], 2) if ratios else None}")
        if cursor and not cursor.busy and ratios and min(ratios.values()) < 0.6 and now - traced >= 0.5:
            traced = now
            log("near " + " ".join(f"{f}={r:.2f}" for f, r in ratios.items()) + " allowed=" + ",".join(sorted(allowed)))
        if cursor:
            event = cursor.update(ratios, allowed, point, now)
            device.drain()
            if event and (event.startswith("click") or now - told >= 0.5):
                told = now
                log(event)
                send(gesture=event)
            if cursor.busy:
                pinching = pinching or cursor.state != "press"
                continue
        if pinching:
            pinching = False
            engine = Engine()
            engine.quiet_until = now + 1.2
        action = engine.update(name, x, now)
        if action:
            log(f"action {action}")
            subprocess.Popen(ACTIONS[action], stdout=subprocess.DEVNULL)
            send(gesture=action)
    return 0


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    held = []
    try:
        code = run(sys.argv[1], held)
    finally:
        for cursor in held:
            if cursor and cursor.busy:
                cursor.release()
    sys.exit(code)
