# Poker

No-limit Texas Hold'em in 3D, for 2 to 6 players: alone against the computer, or with friends. Play chips only, no real money. French and English.

![The table](docs/table.jpg)

## Play in the browser

**https://amenksouri.github.io/poker_game/**

Works on a computer, and on a phone held sideways. To play together, one player chooses **Host a table** and sends the six-letter code or the invitation link; the others open the link. The host's browser deals the cards, so it must stay open.

Browser players meet browser players, and installed games meet installed games; the two cannot share a table.

## Installed version (Windows, Android)

Build it with the commands below, then open `build/windows/Poker.exe`, or copy `build/android/Poker.apk` to a phone (Android 7 or later) and allow the installation when Android asks.

One player chooses **Host a table**, the others **Join a table**. Tables on the same Wi-Fi appear by themselves; otherwise type the host's address. Windows and Android players can share a table. Over the Internet, the host's router must forward UDP port 47787 (UDP 47788 is only used to find tables on the local network).

If a player leaves, the computer plays their seat until they come back with the same name.

## How browser rooms work

GitHub Pages only serves files, so there is no game server. Players are linked directly with WebRTC. Two public MQTT brokers (EMQX and HiveMQ) introduce them, with messages encrypted using the room code, and public STUN servers (Google and Cloudflare) help find a route. Players in the same room can learn each other's IP address, as in any direct connection. Some company or mobile networks block direct links; try another network if joining fails.

The host's device deals and checks every move, and each player only receives their own cards. Only the host could cheat, by modifying the game.

## Develop

Godot 4.8. `scripts/core` holds the rules, betting and computer players; `scripts/net` the tables and rooms; `scripts/table` the 3D table; `scripts/ui` the menus.

    godot --headless --path . -s tests/run_tests.gd -- 5 1     # rules and full matches: [matches] [seed]
    godot --headless --path . --export-release Windows build/windows/Poker.exe
    godot --headless --path . --export-release Android build/android/Poker.apk
    godot --headless --path . --export-release Web build/web/index.html
    python tools/make_chips.py                                  # redraw chips, icons and chip sounds

To publish the browser version, push the content of `build/web` to the `gh-pages` branch. **Settings > Pages** must use **Deploy from a branch**, `gh-pages`, `/ (root)`.
