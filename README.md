# Twizzler Tantrum

A portrait Godot 4.3 sandbox set in a British TV studio kitchen. Jeremy Olivehair is a fictional cartoon chef with a lot to say about school dinners. Play as long as you like with an unlimited supply of turkey twizzlers. Select **Play** to start. **Menu** returns to the title and clears the current session.

<img src="docs/title.webp" width="30%" alt="Twizzler Tantrum title screen"> <img src="docs/studio.webp" width="30%" alt="Jeremy in the studio kitchen"> <img src="docs/feed.webp" width="30%" alt="Jeremy reacting in Feed mode">

| Mode | Touch or mouse |
| --- | --- |
| Whip | Swipe or click and drag across Jeremy. Each swipe can land one hit. |
| Throw | Flick towards Jeremy or make a quick drag and release. Faster flicks hit harder. Twizzlers bounce off the floor and walls, and occasionally stick to clothing. |
| Feed | Drag a twizzler from anywhere in the play area into Jeremy's mouth. |

Jordan Ramside drops by after 15 seconds of inactivity, a streak of weak hits or misses, and sometimes after a streak of powerful hits.

Drag a twizzler onto the microwave and select **Cook** to fire a hot volley. It holds up to three twizzlers. Select **Grab Jeremy**, drag him into the blender jar, then select **Blend**. His twizzler form works with Whip, Throw and Feed.

Use **Reset** to clear both counters, stains, stuck food, belly growth, and both appliances instantly. Use **Sound** to mute or unmute the original synthesized effects. The optional advertising adapter ships inactive.

## Run and test

Install **Godot 4.3 stable**. Open `project.godot` in the Project Manager and press **F6** with `main.tscn` open or **F5** from anywhere in the editor.

```sh
godot --headless --editor --import --quit
godot --headless --script res://tests/smoke.gd
```

The smoke test runs mouse and touch gestures against the live physics scene and checks counters, ragdoll motion, sticking, bouncing, feeding, reset, and object limits. On the Codex Cloud Linux machine, `bash scripts/setup-cloud.sh` installs the verified 4.3 editor and Web templates under `/workspace/godot43`.

## Export

Install the matching 4.3 export templates using **Editor → Manage Export Templates**. The **Web** preset uses the Compatibility renderer and single-threaded templates. Serve the exported directory over HTTP or HTTPS. On a phone, use a current browser with WebGL 2 and touch support.

```sh
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python3 -m http.server 3000 --directory build/web
```

For a native Android build, install the Android SDK and JDK 17, configure their paths in Godot's Editor Settings, and add an Android preset in **Project → Export**. For a native iPhone build, use Godot 4.3 on macOS with Xcode, add an iOS preset, and provide your bundle identifier, signing team, and provisioning. Both native targets use the project's portrait setting and touch controls.

## Deploy to GitHub Pages

Set **Settings → Pages → Build and deployment → Source** to **GitHub Actions** once. A pull request runs the smoke test and builds the Web export. Pushes to `main` deploy the tested build automatically. Use **Actions → Godot Web and GitHub Pages → Run workflow** on `main` for a manual deployment. The GitHub Pages deployment job reports the published URL.

After deployment, open https://sambreakgod.github.io/twizzler-tantrum/ in a WebGL 2 browser. Tap or click the game to enable browser audio. The game fits its portrait play area inside the available screen and keeps swipes on the canvas. The animated logo and progress bar appear while Godot starts.

The interface uses Lilita One by Juan Montoreano, distributed under the [SIL Open Font License](art/OFL.txt).
