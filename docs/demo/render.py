#!/usr/bin/env python3
"""Render docs/demo/demo.html into docs/demo.mp4 and docs/demo.gif.

Needs chromium (or google-chrome), ffmpeg and the `websockets` Python module.
    python3 docs/demo/render.py            # full render
    python3 docs/demo/render.py --still 7  # one PNG at t=7s, for checking a scene
"""
import asyncio, base64, json, os, shutil, subprocess, sys, tempfile, time, urllib.request
import websockets

HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.dirname(HERE)
FPS = 30
SCALE = 1.5  # 1280x720 page -> 1920x1080 video


async def main():
    still = float(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[1] == '--still' else None
    browser = shutil.which('chromium-browser') or shutil.which('chromium') or shutil.which('google-chrome')
    profile = tempfile.mkdtemp(prefix='eqs-demo-')
    proc = subprocess.Popen([browser, '--headless=new', '--remote-debugging-port=9333', f'--user-data-dir={profile}',
                             '--hide-scrollbars', '--force-color-profile=srgb', 'about:blank'],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for _ in range(50):
            try:
                tabs = json.load(urllib.request.urlopen('http://127.0.0.1:9333/json'))
                break
            except OSError:
                time.sleep(.2)
        ws_url = next(t['webSocketDebuggerUrl'] for t in tabs if t['type'] == 'page')
        async with websockets.connect(ws_url, max_size=2**28) as ws:
            n = 0

            async def cmd(method, **params):
                nonlocal n
                n += 1
                await ws.send(json.dumps({'id': n, 'method': method, 'params': params}))
                while True:
                    msg = json.loads(await ws.recv())
                    if msg.get('id') == n:
                        if 'error' in msg:
                            raise RuntimeError(msg['error'])
                        return msg.get('result', {})

            await cmd('Emulation.setDeviceMetricsOverride', width=1280, height=720, deviceScaleFactor=SCALE, mobile=False)
            await cmd('Page.enable')
            await cmd('Page.navigate', url='file://' + os.path.join(HERE, 'demo.html'))
            await asyncio.sleep(1.5)
            dur = (await cmd('Runtime.evaluate', expression='DURATION', returnByValue=True))['result']['value']

            async def shot(t):
                r = await cmd('Runtime.evaluate', expression=f'render({t})', exceptionDetails=True)
                if 'exceptionDetails' in r:
                    raise RuntimeError(r['exceptionDetails'])
                return base64.b64decode((await cmd('Page.captureScreenshot', format='png'))['data'])

            if still is not None:
                out = os.path.join(tempfile.gettempdir(), f'eqs-still-{still}.png')
                open(out, 'wb').write(await shot(still))
                print(out)
                return

            frames = tempfile.mkdtemp(prefix='eqs-frames-')
            total = int(dur * FPS)
            for i in range(total):
                open(os.path.join(frames, f'{i:05d}.png'), 'wb').write(await shot(i / FPS))
                if i % 150 == 0:
                    print(f'frame {i}/{total}', flush=True)
    finally:
        proc.terminate()
        shutil.rmtree(profile, ignore_errors=True)

    src = os.path.join(frames, '%05d.png')
    mp4, gif = os.path.join(DOCS, 'demo.mp4'), os.path.join(DOCS, 'demo.gif')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS), '-i', src, '-c:v', 'libx264',
                    '-pix_fmt', 'yuv420p', '-crf', '20', '-preset', 'slow', '-movflags', '+faststart', mp4], check=True)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS), '-i', src, '-vf',
                    'fps=15,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];'
                    '[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle', gif], check=True)
    shutil.rmtree(frames, ignore_errors=True)
    for f in (mp4, gif):
        print(f, f'{os.path.getsize(f) / 1e6:.1f} MB')


asyncio.run(main())
