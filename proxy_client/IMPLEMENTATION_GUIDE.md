\# Implementation Guide



\## 1. Directory structure



```

proxy\_client/

├── lib/

│   ├── main.dart

│   ├── core/

│   │   ├── clash\_ffi.dart            # FFI bindings (provided)

│   │   └── platform\_vpn\_bridge.dart  # MethodChannel <-> Kotlin/Windows

│   ├── providers/

│   │   ├── clash\_providers.dart      # connection + traffic (provided)

│   │   ├── profiles\_provider.dart    # multi-profile list/active profile

│   │   └── rules\_provider.dart       # rules editor state

│   ├── models/

│   │   ├── profile.dart

│   │   ├── proxy\_group.dart

│   │   └── rule.dart

│   ├── data/

│   │   ├── subscription\_parser.dart  # Clash YAML -> models

│   │   └── profile\_repository.dart   # disk persistence

│   ├── ui/

│   │   ├── theme/app\_theme.dart

│   │   ├── home/home\_screen.dart

│   │   ├── profiles/profiles\_screen.dart

│   │   ├── proxies/proxy\_group\_screen.dart

│   │   ├── rules/rules\_editor\_screen.dart

│   │   └── logs/logs\_screen.dart

│   └── router/app\_router.dart

├── android/app/src/main/

│   ├── kotlin/.../vpn/VpnCoreService.kt   # provided

│   └── jniLibs/{arm64-v8a,armeabi-v7a,x86\_64}/libclash.so

├── windows/

│   ├── runner/                # default Flutter Windows runner

│   └── clash.dll              # copied in by build.sh / CMake

├── go\_engine/

│   ├── go.mod                 # provided

│   ├── clashbridge.go         # provided

│   └── build.sh               # provided

├── pubspec.yaml                # provided

└── IMPLEMENTATION\_GUIDE.md     # this file

```



\## 2. Two architecture decisions worth knowing up front



\*\*FFI loads the engine in-process — no JNI needed for the engine itself.\*\*

Because Flutter and the Go shared library both run inside your app's

single OS process, `dart:ffi` calls `ClashStart`/`ClashStop` directly.

Kotlin's only job is the part Dart structurally cannot do: requesting

the VPN permission and calling `VpnService.Builder.establish()`. Don't

build a second JNI layer just to "also" talk to the Go core from Kotlin

— one bridge (FFI) is enough.



\*\*A real risk with this approach: Go's runtime and Android signal handling.\*\*

`gomobile bind` (producing an `.aar` + JNI bindings) is the path most

production Clash-style Android apps use, specifically because Go's

runtime needs control of certain POSIX signals for its garbage collector

and goroutine scheduler, and `gomobile` handles the JNI attach/detach and

signal-chaining dance for you. Plain `cgo -buildmode=c-shared` loaded via

`dart:ffi` (what's scaffolded here, matching your original ask) is

lighter-weight and works in practice, but you are responsible for that

signal-chaining yourself if you hit crashes under load. If you see

mysterious native crashes only on physical devices, that's the first

thing to suspect — and falling back to gomobile + a thin Kotlin/JNI

relay is a reasonable escape hatch.



\*\*Windows TUN is likely already solved for you.\*\* mihomo's tun stack

wraps Wintun (the same driver WireGuard uses) directly in Go. You

probably don't need custom C++ TUN code at all — just ship `wintun.dll`

next to your app and make sure the process runs elevated (creating a

Wintun adapter requires admin rights). Use `window\_manager` for the

custom frameless title bar instead, and request elevation via the app

manifest (`requestedExecutionLevel="requireAdministrator"`) rather than

writing native C++.



\## 3. Build steps



\### 3.1 Go engine

1\. `cd go\_engine \&\& go mod tidy` after confirming the mihomo version tag.

2\. Wire the `TODO`s in `clashbridge.go`: `ClashGetTraffic` (mihomo's

&#x20;  `statistic` package), `ClashGetProxies`/`ClashSelectProxy` (the

&#x20;  `tunnel` + `adapter/outboundgroup` packages), and `ClashSetTunFD`

&#x20;  (see 3.3).

3\. `./build.sh` to cross-compile for all four targets at once.



\### 3.2 Dart FFI + Riverpod

`clash\_ffi.dart` and `clash\_providers.dart` are ready to drop in. Wrap

your `MaterialApp`/`CupertinoApp` in `ProviderScope` in `main.dart`.



\### 3.3 Android TUN bridging (the hardest part)

1\. `VpnCoreService.kt` requests the VPN permission, builds the TUN

&#x20;  interface, and gets a raw fd from `ParcelFileDescriptor`.

2\. Forward that fd to Dart over a `MethodChannel` (`platform\_vpn\_bridge.dart`).

3\. Dart calls `ClashEngine.instance.setTunFd(fd)`.

4\. \*\*The protect() callback problem:\*\* before the Go engine dials any

&#x20;  upstream server, that new socket must be exempted from the VPN route

&#x20;  via `VpnService.protect(fd)` — otherwise it loops back into the

&#x20;  tunnel forever. The clean way: in Go, set a custom `Control` function

&#x20;  on your `net.Dialer` that captures the raw socket fd, then call back

&#x20;  into Kotlin (via a Dart `NativeCallable` + MethodChannel, or via JNI

&#x20;  if you adopt the gomobile path from section 2) to invoke

&#x20;  `protectSocket(fd)` synchronously before `connect()` proceeds. This

&#x20;  round-trip is genuinely the fiddliest part of the whole project —

&#x20;  budget real time for it, and look at how FlClash/clash-for-android

&#x20;  solve it in their source if you get stuck.



\### 3.4 Windows

1\. `build.sh` drops `clash.dll` into `windows/`.

2\. Vendor `wintun.dll` from https://www.wintun.net/ into the same folder.

3\. Set `requestedExecutionLevel="requireAdministrator"` in the Windows

&#x20;  app manifest so the Wintun adapter can be created.

4\. Use `window\_manager` for a frameless custom title bar and

&#x20;  `tray\_manager` for a minimize-to-tray icon — both fit a minimal UI

&#x20;  better than the default Win32 chrome.



\### 3.5 Subscription parsing

Clash subscriptions are just YAML with `proxies`, `proxy-groups`, and

`rules` top-level keys. A minimal parser:



```dart

import 'package:yaml/yaml.dart';



ParsedProfile parseClashYaml(String raw) {

&#x20; final doc = loadYaml(raw) as YamlMap;

&#x20; final proxies = (doc\['proxies'] as YamlList?) ?? YamlList();

&#x20; final groups = (doc\['proxy-groups'] as YamlList?) ?? YamlList();

&#x20; final rules = (doc\['rules'] as YamlList?) ?? YamlList();

&#x20; return ParsedProfile(

&#x20;   proxies: proxies.map((p) => Proxy.fromYaml(p)).toList(),

&#x20;   groups: groups.map((g) => ProxyGroup.fromYaml(g)).toList(),

&#x20;   rules: rules.map((r) => Rule.fromString(r.toString())).toList(),

&#x20; );

}

```



For base64-encoded subscription bodies (common with some panels),

decode before calling `loadYaml`. Use `yaml\_edit` rather than

re-serializing through `yaml`'s own writer when the rules editor saves

changes — it preserves comments/ordering instead of reformatting the

whole file.



\### 3.6 UI — design direction

You asked for something modern and minimal, deliberately unlike

FlClash. A few concrete ways to make that true rather than aspirational:



\- Pick one accent color and one signature moment — e.g. the connect

&#x20; toggle itself (a single large control, not a switch + status text +

&#x20; icon all doing the same job) — and keep every other screen quiet:

&#x20; one type scale, generous spacing, no decorative icons next to every

&#x20; list item.

\- Name things by what the person controls: "Proxies," "Rules,"

&#x20; "Profiles," "Logs" — not "Outbound config" or "Core settings."

\- Logs and the rules editor are inherently dense — lean into a

&#x20; monospace utility face there specifically, while the home/profile

&#x20; screens use a single clean sans for everything else. That contrast

&#x20; is more distinctive than using one font everywhere.

\- Treat the disconnected state as more than a gray button: a true

&#x20; empty/idle state is a chance to say what to do next ("Add a profile

&#x20; to get started"), not just absence of color.



\## 4. Battery / CPU checklist (matches your "max savings" choice)



\- \*\*No background timers, period.\*\* `TrafficController` only refreshes

&#x20; on an explicit call. Don't add `WorkManager`/`AlarmManager` jobs for

&#x20; auto-updating subscriptions — make that a manual "Update" button on

&#x20; the Profiles screen.

\- \*\*Live stats are screen-scoped.\*\* `startLiveMode()`/`stopLiveMode()`

&#x20; must be called from a screen's lifecycle (`initState`/`dispose`), so

&#x20; the moment the user leaves Home, the 3s timer stops entirely.

\- \*\*Notification importance: LOW\*\*, and only call `notify()` again on

&#x20; state changes (connected/disconnected), never per traffic tick —

&#x20; that's already reflected in `VpnCoreService`.

\- \*\*Prefer mihomo's `tun-stack: system` over `gvisor`\*\* in the YAML

&#x20; config where your target devices support it — the gVisor userspace

&#x20; stack re-implements the TCP/IP stack in software and costs

&#x20; meaningfully more CPU per packet than letting the OS handle routing.

\- \*\*Set `log-level: warning` or `silent` in release builds.\*\* Verbose

&#x20; per-connection logging is a real, easy-to-miss CPU and disk-I/O cost

&#x20; — it's tempting to leave it on "info" from development and ship that.

\- \*\*Strip and trim Go binaries:\*\* `-ldflags="-s -w" -trimpath` (already

&#x20; in `build.sh`) — smaller, slightly faster-loading binaries.

\- \*\*Avoid wake locks.\*\* A foreground `VpnService` already gets normal

&#x20; Doze exemptions for an active VPN; you don't need `PowerManager.WakeLock`

&#x20; on top of it. Adding one defeats the OS's own power management.

\- \*\*MTU matters:\*\* too low fragments every packet (more syscalls, more

&#x20; CPU); 9000 (used in the scaffold) or your provider's recommended value

&#x20; avoids that without over-allocating buffers.

\- \*\*Re-render less:\*\* bind the traffic graph widget to only

&#x20; `trafficControllerProvider`, not the whole connection state — Riverpod

&#x20; scoping prevents unrelated state changes from triggering chart redraws.



\## 5. Suggested build order

1\. Go engine builds and runs standalone (no Flutter yet) against a

&#x20;  test config — confirm `ClashStart`/`ClashStop` work via a small Go

&#x20;  test harness.

2\. Cross-compile for Android/Windows, wire `clash\_ffi.dart`, confirm

&#x20;  `DynamicLibrary.open` succeeds on both platforms.

3\. Android VPN permission flow + TUN bridging (section 3.3) — the

&#x20;  highest-risk piece, do it before investing in UI polish.

4\. Riverpod state layer, then UI screens in order: Home → Profiles →

&#x20;  Proxies → Rules → Logs.

5\. Windows Wintun + elevation, then the frameless window/tray polish.



