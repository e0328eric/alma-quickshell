import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    readonly property var options: Config.launcher

    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    component Title: Text {
        color: Theme.text
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }

    component Note: Text {
        Layout.fillWidth: true
        color: Theme.muted
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.Wrap
    }

    // The entries of a list, each with a button to take it out.
    component Entries: Flow {
        id: entries

        property var values: []
        property var label: value => value
        signal changed(var values)

        Layout.fillWidth: true
        visible: values.length > 0
        spacing: 6

        Repeater {
            model: entries.values

            Rectangle {
                id: entry
                required property var modelData

                width: name.implicitWidth + 44
                height: 30
                radius: Theme.radius
                color: Theme.raised

                Text {
                    id: name
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: entries.label(entry.modelData)
                    color: Theme.text
                    font.pixelSize: Theme.fontNormal
                }
                IconButton {
                    anchors.right: parent.right
                    implicitWidth: 28
                    implicitHeight: 30
                    iconSize: 14
                    icon.name: "window-close"
                    Accessible.name: "Remove " + name.text
                    onClicked: entries.changed(entries.values.filter(v => v !== entry.modelData))
                }
            }
        }
    }

    // A box that adds what is typed to a list.
    component Adder: TextBox {
        id: adder

        property var values: []
        property string hint
        signal changed(var values)

        Layout.fillWidth: true
        onEdited: text => {
            const value = text.trim()
            if (value !== "" && !values.includes(value)) changed(values.concat([value]))
        }

        Text {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: adder.text === ""
            text: adder.hint
            color: Theme.muted
            font.pixelSize: Theme.fontNormal
        }
    }

    ColumnLayout {
        id: content
        width: page.width - 14
        spacing: 10

        // Apps

        RowLayout {
            Title { text: "Apps"; Layout.fillWidth: true }
            Toggle {
                checked: page.options.apps.enabled
                onToggled: page.options.apps.enabled = checked
            }
        }
        RowLayout {
            spacing: 8
            visible: page.options.apps.enabled

            Dropdown {
                implicitWidth: 240
                options: [
                    { label: "Show all except these", value: "hide" },
                    { label: "Show only these", value: "only" }
                ]
                value: page.options.apps.mode
                onPicked: v => page.options.apps.mode = v
            }
            Dropdown {
                Layout.fillWidth: true
                options: [{ label: "Add an app…", value: "" }].concat(Search.allApps
                    .filter(a => !page.options.apps.list.includes(a.id))
                    .map(a => ({ label: a.name, value: a.id })))
                value: ""
                onPicked: v => { if (v !== "") page.options.apps.list = page.options.apps.list.concat([v]) }
            }
        }
        Entries {
            visible: page.options.apps.enabled && values.length > 0
            values: page.options.apps.list
            label: id => Search.allApps.find(a => a.id === id)?.name ?? id
            onChanged: v => page.options.apps.list = v
        }

        // Files

        RowLayout {
            Layout.topMargin: 12
            Title { text: "Files"; Layout.fillWidth: true }
            Toggle {
                checked: page.options.files.enabled
                onToggled: page.options.files.enabled = checked
            }
        }
        ColumnLayout {
            visible: page.options.files.enabled
            spacing: 10

            Note { text: "Search in these folders" }
            Entries {
                values: page.options.files.folders
                onChanged: v => page.options.files.folders = v
            }
            Adder {
                hint: "Add a folder, such as ~/Documents"
                values: page.options.files.folders
                onChanged: v => page.options.files.folders = v
            }

            Note { text: "Skip these: names, patterns such as *.o, or full paths"; Layout.topMargin: 6 }
            Entries {
                values: page.options.files.skip
                onChanged: v => page.options.files.skip = v
            }
            Adder {
                hint: "Add something to skip"
                values: page.options.files.skip
                onChanged: v => page.options.files.skip = v
            }

            RowLayout {
                spacing: 16

                Field {
                    label: "Hidden files"
                    Toggle {
                        text: checked ? "Included" : "Left out"
                        checked: page.options.files.hidden
                        onToggled: page.options.files.hidden = checked
                    }
                }
                Field {
                    label: "Files among other results"
                    NumberField {
                        Layout.fillWidth: true
                        value: page.options.files.shown
                        onEdited: v => page.options.files.shown = Math.max(0, Math.min(v, 50))
                    }
                }
                Field {
                    label: "Open folders with"
                    TextBox {
                        Layout.fillWidth: true
                        value: page.options.files.folderApp
                        onEdited: v => page.options.files.folderApp = v.trim()

                        Text {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            visible: parent.text === ""
                            text: "System default"
                            color: Theme.muted
                            font.pixelSize: Theme.fontNormal
                        }
                    }
                }
            }
            RowLayout {
                Note {
                    text: Search.readingFiles ? "Reading the folders…"
                        : Search.fileCount === 0 ? "No files found in these folders."
                        : `${Search.fileCount.toLocaleString(Qt.locale(), "f", 0)} files and folders. The list is updated whenever the launcher opens.`
                }
                TextButton {
                    text: "Update now"
                    enabled: !Search.readingFiles
                    onClicked: Search.refreshFiles()
                }
            }
        }

        // Web

        RowLayout {
            Layout.topMargin: 12
            Title { text: "Web search"; Layout.fillWidth: true }
            Toggle {
                checked: page.options.web.enabled
                onToggled: page.options.web.enabled = checked
            }
        }
        ColumnLayout {
            visible: page.options.web.enabled
            spacing: 6

            Dropdown {
                implicitWidth: 240
                options: page.options.web.sites.map(s => ({ label: "Search with " + s.name, value: s.keyword }))
                value: page.options.web.engine
                onPicked: v => page.options.web.engine = v
            }
            Note {
                Layout.topMargin: 4
                text: "Type a keyword and a space to search one site directly, as in “gh quickshell”. {query} is where the text goes."
            }

            Repeater {
                model: page.options.web.sites.length

                RowLayout {
                    id: site
                    required property int index
                    readonly property var info: page.options.web.sites[index]

                    function change(key, value) {
                        // Keep the main search engine when its keyword changes.
                        const main = key === "keyword" && info.keyword === page.options.web.engine
                        page.options.web.sites = page.options.web.sites.map((s, i) =>
                            i === index ? Object.assign({}, s, { [key]: value.trim() }) : s)
                        if (main) page.options.web.engine = value.trim()
                    }

                    spacing: 6

                    TextBox {
                        Layout.preferredWidth: 80
                        value: site.info?.keyword ?? ""
                        onEdited: v => site.change("keyword", v)
                    }
                    TextBox {
                        Layout.preferredWidth: 150
                        value: site.info?.name ?? ""
                        onEdited: v => site.change("name", v)
                    }
                    TextBox {
                        Layout.fillWidth: true
                        value: site.info?.url ?? ""
                        onEdited: v => site.change("url", v)
                    }
                    IconButton {
                        iconSize: 16
                        icon.name: "window-close"
                        Accessible.name: "Remove " + (site.info?.name ?? "")
                        onClicked: page.options.web.sites = page.options.web.sites.filter((s, i) => i !== site.index)
                    }
                }
            }
            TextButton {
                text: "Add a site"
                onClicked: page.options.web.sites = page.options.web.sites.concat([
                    { keyword: "", name: "New site", url: "https://example.com/search?q={query}" }
                ])
            }
        }

        // The rest

        Title { text: "Other"; Layout.topMargin: 12 }
        RowLayout {
            spacing: 16

            Field {
                label: "Calculator"
                Toggle {
                    text: checked ? "On" : "Off"
                    checked: page.options.calculator
                    onToggled: page.options.calculator = checked
                }
            }
            Field {
                label: "Commands that start with >"
                Toggle {
                    text: checked ? "On" : "Off"
                    checked: page.options.commands
                    onToggled: page.options.commands = checked
                }
            }
            Field {
                label: "Terminal"
                TextBox {
                    Layout.fillWidth: true
                    value: page.options.terminal
                    onEdited: v => { if (v.trim() !== "") page.options.terminal = v.trim() }
                }
            }
        }
        RowLayout {
            Note { text: "Apps and files you open often come up first." }
            TextButton {
                text: "Forget what I opened"
                onClicked: Search.forget()
            }
        }
    }
}
