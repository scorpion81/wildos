import QtQuick
import QtQuick.Layouts
import WildOS.Files
import WildOS.UI as UI

// Rename a network drive in the sidebar, so it can show a name of the
// user's choosing instead of the host or share folder Files generate
// from the address. Empty keeps the generated name.
UI.Dialog {
    id: dialog

    property url driveUrl

    function show(url) {
        driveUrl = url;
        nameBox.text = PlacesModel.driveDisplayName(url);
        open();
        nameBox.forceActiveFocus();
    }

    function save() {
        PlacesModel.setDriveName(driveUrl, nameBox.text.trim());
        close();
    }

    title: qsTr("Rename network drive")
    text: qsTr("Choose a name for %1.").arg(dialog.driveUrl.toString())

    UI.Label {
        Layout.fillWidth: true
        text: qsTr("Display name")
        font.weight: UI.Style.weightMedium
    }

    UI.TextField {
        id: nameBox
        Layout.fillWidth: true
        Accessible.name: qsTr("Display name")
        Keys.onReturnPressed: dialog.save()
        Keys.onEnterPressed: dialog.save()
    }

    UI.Label {
        Layout.fillWidth: true
        text: qsTr("Leave empty to keep the generated name (share folder, or the host).")
        font.pixelSize: UI.Style.px(12)
        color: UI.Style.inkMuted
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
            text: qsTr("Save")
            onClicked: dialog.save()
        }
    ]
}