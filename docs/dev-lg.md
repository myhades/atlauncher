# LG development checkout

The dev-lg branch follows v1.0.5 with Home Chooser registration and four Top Shelf items per provider.

## Iterate on the backdrop

Set the SSH destination once with git config --local atlauncher.tv root@YOUR_TV. From the repository root, edit app/Backdrop.qml (transitions between the two layers) or app/SceneLayer.qml (rendering within each layer). Run:

    python scripts/dev.py deploy Backdrop.qml SceneLayer.qml

List each additional changed runtime QML or JavaScript file by filename. The command connects to the LG over SSH, backs up replaced files under /var/lib/atlauncher/backups/qml-*, reopens ATLauncher and checks the foreground application. Check the visual result in the relay. A successful launch check does not validate every scene or animation.

## Build an installable package

    python scripts/dev.py build

Requires Python, Git, Node.js and npm on the laptop. The first build downloads the pinned LG CLI. Output is in dist/. Use git add for new app assets before packaging. Local keys, preview.qml, user fonts and on-TV settings are excluded. The package uses the installed application's ID and version. Installing a full IPK can replace its QML service registration. For animation edits use the deploy command above.
