REAL WORLD 2026 - a Wrestling Manager database
===============================================

Twenty real promotions with their championships, weekly shows, TV homes and biggest annual shows, plus 28 TV networks and
41 real venues. There are NO real wrestlers: every roster is generated, so you build the world's stars yourself.

Install: put this folder in the game's databases folder (Main Menu -> Custom Databases & Community Mods -> Open Folder;
on Windows that is %APPDATA%\Godot\app_userdata\Wrestling Manager\databases\). Then New Game -> pick "Real World 2026".

At New Game you choose which promotion to run; the other nineteen are your rivals, each with its real titles, weekly show,
network and flagship.

Files:
  promotions.json  - the 20 promotions (tiers, home territories, brands, titles, TV shows, flagship shows)
  tv_networks.json - the networks that offer TV deals in this world
  venues.json      - real arenas and halls, from Korakuen Hall to Wembley Stadium

Notes:
  - Accurate to the best of my knowledge as of 2026, but title lineups, TV networks and air nights change often - edit
    the JSON to bring anything up to date. Capacities are approximate (wrestling configuration).
  - Tiers are the game's scale, not a ranking of quality.
  - No logos are included. Add a square image to this folder and a "logo": "file.png" line to a promotion if you want one.
  - A promotion's TV shows are limited by its tier's TV slots (Global 3, National 2, Regional 1, Independent 0).
  - Rivals keep up to six of their singles titles; tag and trios belts only exist for the promotion you run.
  - Rivals run a big show every month; the flagship (WrestleMania, Wrestle Kingdom...) is the one in its "flagship_month".
