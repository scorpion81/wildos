import QtQuick
import QtQuick.Layouts
import WildOS.Files
import WildOS.UI as UI

// Map network drive, as in File Explorer: a shared folder on another
// computer or a NAS joins This computer and the sidebar, and opens at
// once. A Windows or NAS share (\\nas\Media) becomes a real folder in
// Network in the Home folder, which every app can open, and comes back by
// itself at start-up. A share that needs a user name and password asks for
// them here, the first time and whenever they stop working.
UI.Dialog {
    id: dialog

    property bool tried: false
    // The share being connected, and what it needs next.
    property url address
    property bool busy: false
    property bool login: false
    property string problem
    readonly property var check: FileOps.checkNetworkDrive(addressBox.text)
    readonly property string shareText: dialog.address.toString().length > 0
        ? "\\\\" + decodeURIComponent(dialog.address.toString().replace(/^smb:\/\//, "")).replace(/\//g, "\\")
        : ""
    // What the drive will show: a typed name wins, then an already-saved
    // name for this address (#535), then the automatic name (host/share).
    readonly property string effectiveName: dialog.nameBox.text.trim().length > 0
        ? dialog.nameBox.text.trim()
        : ((dialog.check.savedName ?? "").length > 0 ? dialog.check.savedName : dialog.check.name)

    signal mapped(url address)

    title: login ? qsTr("Enter network password") : qsTr("Map network drive")
    text: login ? qsTr("Type the user name and password for %1.").arg(shareText)
                : qsTr("A shared folder on another computer or a NAS, listed with your drives.")

    function startOver() {
        tried = false;
        busy = false;
        login = false;
        problem = "";
        address = "";
        userBox.text = "";
        passwordBox.text = "";
    }

    function show() {
        startOver();
        addressBox.text = "";
        open();
        addressBox.forceActiveFocus();
    }

    // A mapped drive that needs its password again.
    function askPassword(share, message) {
        startOver();
        address = share;
        addressBox.text = shareText;
        login = true;
        problem = message;
        open();
        userBox.forceActiveFocus();
    }

    function map() {
        if (busy) {
            return;
        }
        if (login) {
            if (userBox.text.trim().length === 0) {
                userBox.forceActiveFocus();
                return;
            }
            problem = "";
            busy = true;
            FileOps.connectNetworkDrive(address, userBox.text.trim(), passwordBox.text);
            return;
        }
        tried = true;
        if (!check.ok) {
            addressBox.forceActiveFocus();
            return;
        }
        const share = FileOps.mapNetworkDrive(addressBox.text);
        if (share.toString().length > 0 && FileOps.isFolderShare(share)) {
            problem = "";
            address = share;
            busy = true;
            return;
        }
        // Non-SMB shares (sftp/webdav/ftp) are saved immediately by mapNetworkDrive,
        // so the display name can be written right away through the same KConfig
        // path the rename feature uses (#535). SMB folder shares go through the
        // connect flow below; their name is set once the connection succeeds.
        if (share.toString().length > 0 && nameBox.text.trim().length > 0) {
            FileOps.renameNetworkDrive("network:" + share.toString(), nameBox.text.trim());
        }
        close();
        if (share.toString().length > 0) {
            dialog.mapped(share);
        }
    }

    Connections {
        target: FileOps
        enabled: dialog.visible && dialog.busy
        function onNetworkDriveResult(share, state, message, folder) {
            // One of the two can write a space as %20 (#535).
            if (decodeURIComponent(share.toString()) !== decodeURIComponent(dialog.address.toString())) {
                return;
            }
            dialog.busy = false;
            if (state === "connected") {
                // SMB folder shares are only in the drive list once connected,
                // so the display name is written here, after the connection
                // succeeded, through the same KConfig path as the rename feature.
                if (nameBox.text.trim().length > 0) {
                    FileOps.renameNetworkDrive("network:" + share.toString(), nameBox.text.trim());
                }
                dialog.close();
                dialog.mapped(folder);
            } else if (state === "password") {
                const first = !dialog.login;
                dialog.login = true;
                dialog.problem = message;
                if (first) {
                    userBox.forceActiveFocus();
                } else {
                    passwordBox.selectAll();
                    passwordBox.forceActiveFocus();
                }
            } else {
                dialog.problem = message;
            }
        }
    }

    UI.Label {
        Layout.fillWidth: true
        visible: !dialog.login
        text: qsTr("Folder")
        font.weight: UI.Style.weightMedium
    }

    UI.TextField {
        id: addressBox
        Layout.fillWidth: true
        visible: !dialog.login
        enabled: !dialog.busy
        Accessible.name: qsTr("Folder")
        placeholderText: "\\\\nas\\Media"
        error: dialog.tried && !dialog.check.ok
        Keys.onReturnPressed: dialog.map()
        Keys.onEnterPressed: dialog.map()
    }

    // Optional display name for the mapped drive, like File Explorer's rename.
    // Left empty, the drive keeps the name it came with; typing one replaces it.
    UI.Label {
        Layout.fillWidth: true
        visible: !dialog.login
        text: qsTr("Name")
        font.weight: UI.Style.weightMedium
    }

    UI.TextField {
        id: nameBox
        Layout.fillWidth: true
        visible: !dialog.login
        enabled: !dialog.busy
        maximumLength: 64
        Accessible.name: qsTr("Name")
        placeholderText: qsTr("e.g. NAS-Media")
        Keys.onReturnPressed: dialog.map()
        Keys.onEnterPressed: dialog.map()
    }

    UI.Label {
        Layout.fillWidth: true
        visible: !dialog.login
        text: dialog.busy ? qsTr("Connecting to %1…").arg(dialog.shareText)
              : dialog.problem.length > 0 ? dialog.problem
              : dialog.tried && !dialog.check.ok ? (dialog.check.message ?? "")
              : dialog.check.ok ? qsTr("It will show as %1").arg(dialog.effectiveName)
              : qsTr("The computer's name and the shared folder, such as %1").arg("\\\\nas\\Media")
        font.pixelSize: UI.Style.px(12)
        color: !dialog.busy && (dialog.problem.length > 0 || (dialog.tried && !dialog.check.ok)) ? UI.Style.danger : UI.Style.inkMuted
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    // Names such as nas are looked up by asking the network, which a public
    // one keeps out.
    UI.PublicNetworkNote {
        Layout.fillWidth: true
        visible: needed && !dialog.login
        onChangeAsked: dialog.close()
    }

    UI.Label {
        Layout.fillWidth: true
        visible: dialog.login
        text: qsTr("User name")
        font.weight: UI.Style.weightMedium
    }

    UI.TextField {
        id: userBox
        Layout.fillWidth: true
        visible: dialog.login
        enabled: !dialog.busy
        Accessible.name: qsTr("User name")
        Keys.onReturnPressed: passwordBox.forceActiveFocus()
        Keys.onEnterPressed: passwordBox.forceActiveFocus()
    }

    UI.Label {
        Layout.fillWidth: true
        visible: dialog.login
        text: qsTr("Password")
        font.weight: UI.Style.weightMedium
    }

    UI.TextField {
        id: passwordBox
        Layout.fillWidth: true
        visible: dialog.login
        enabled: !dialog.busy
        revealable: true
        Accessible.name: qsTr("Password")
        error: dialog.login && dialog.problem.length > 0
        Keys.onReturnPressed: dialog.map()
        Keys.onEnterPressed: dialog.map()
    }

    UI.Label {
        Layout.fillWidth: true
        visible: dialog.login
        text: dialog.busy ? qsTr("Connecting to %1…").arg(dialog.shareText)
              : dialog.problem.length > 0 ? dialog.problem
              : qsTr("Kept on this PC so the drive connects by itself after a restart.")
        font.pixelSize: UI.Style.px(12)
        color: !dialog.busy && dialog.problem.length > 0 ? UI.Style.danger : UI.Style.inkMuted
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    buttons: [
        UI.Button {
            text: qsTr("Cancel")
            onClicked: dialog.close()
        },
        UI.Button {
            kind: "primary"
            text: dialog.login ? qsTr("Connect") : qsTr("Map")
            enabled: !dialog.busy && (dialog.login ? userBox.text.trim().length > 0 : addressBox.text.trim().length > 0)
            onClicked: dialog.map()
        }
    ]
}
