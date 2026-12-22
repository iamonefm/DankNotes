import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

Flickable {
    id: settingsRoot

    required property var backend

    signal closeRequested()

    clip: true
    contentWidth: width
    contentHeight: settingsCol.implicitHeight + 20

    ColumnLayout {
        id: settingsCol

        width: parent.width
        spacing: Theme.spacingM

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                text: "Папка хранилища заметок (Vault)"
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: Theme.cornerRadius
                color: Theme.surfaceContainerHigh
                border.color: Theme.outlineVariant
                border.width: 1

                TextInput {
                    id: vaultSettingInput

                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    verticalAlignment: Text.AlignVCenter
                    text: settingsRoot.backend.vaultPath
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    clip: true
                    onEditingFinished: settingsRoot.backend.updateSetting("vaultPath", text.trim() || "~/Notes")
                }

            }

        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                text: "Шаблон имени быстрой заметки (Ctrl+Shift+N)"
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StyledText {
                Layout.fillWidth: true
                text: "Токены: %Y (год), %m (месяц), %d (день), %H (час), %M (мин), %S (сек)"
                font.pixelSize: Theme.fontSizeSmall - 1
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: Theme.cornerRadius
                color: Theme.surfaceContainerHigh
                border.color: Theme.outlineVariant
                border.width: 1

                TextInput {
                    id: templateSettingInput

                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    verticalAlignment: Text.AlignVCenter
                    text: settingsRoot.backend.noteNameTemplate
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    clip: true
                    onEditingFinished: settingsRoot.backend.updateSetting("noteNameTemplate", text.trim() || "Заметка_%Y-%m-%d_%H-%M-%S")
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Поддерживать формат Neorg (.norg)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Показывать и создавать .norg файлы, включить разметку Neorg в предпросмотре"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.enableNorg ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.enableNorg ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.enableNorg ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        settingsRoot.backend.updateSetting("enableNorg", !settingsRoot.backend.enableNorg);
                        settingsRoot.backend.refreshTree();
                    }
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Всегда запускать в режиме предпросмотра (Vim)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Включено — заметки открываются в просмотре (вход в правку по Insert / i); выключено — запоминается последний режим"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.startInPreview ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.startInPreview ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.startInPreview ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("startInPreview", !settingsRoot.backend.startInPreview)
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Открывать панель слева"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Выключено — выезжает справа, включено — слева"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.panelSide === "left" ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.panelSide === "left" ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.panelSide === "left" ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("openOnLeft", settingsRoot.backend.panelSide !== "left")
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Сдвигать активное окно (в режиме панели)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Включено — сдвигает окна влево/вправо (ExclusionMode.Auto), выключено — открывается поверх окон"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.shiftFocusedWindow ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.shiftFocusedWindow ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.shiftFocusedWindow ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("shiftFocusedWindow", !settingsRoot.backend.shiftFocusedWindow)
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Открывать как отдельное окно композитора"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Включено — стандартное XDG-окно (title: DankNotes), выключено — боковая панель LayerShell"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.windowMode ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.windowMode ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.windowMode ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("windowMode", !settingsRoot.backend.windowMode)
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Сохранять при закрытии"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Принудительно сохранять заметку при закрытии панели или смене файла"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.saveOnClose ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.saveOnClose ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.saveOnClose ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("saveOnClose", !settingsRoot.backend.saveOnClose)
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM
            opacity: settingsRoot.backend.windowMode ? 0.5 : 1

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Закрывать при потере фокуса (в режиме панели)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Автоматически скрывать боковую панель при переключении на другое окно (не действует в режиме отдельного окна)"
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

            }

            Rectangle {
                width: 46
                height: 26
                radius: 13
                color: settingsRoot.backend.closeOnFocusLost ? Theme.primary : Theme.surfaceContainerHighest
                border.color: Theme.outlineVariant
                border.width: 1

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: settingsRoot.backend.closeOnFocusLost ? parent.width - width - 3 : 3
                    color: settingsRoot.backend.closeOnFocusLost ? Theme.onPrimary : Theme.surfaceText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settingsRoot.backend.updateSetting("closeOnFocusLost", !settingsRoot.backend.closeOnFocusLost)
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    text: "Ширина панели (px)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 4

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 6
                            color: panelMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                            StyledText {
                                anchors.centerIn: parent
                                text: "−"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: panelMinusMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var next = Math.max(460, settingsRoot.backend.panelWidth - 20);
                                    settingsRoot.backend.updateSetting("panelWidth", next);
                                    panelWidthInput.text = String(next);
                                }
                            }

                        }

                        TextInput {
                            id: panelWidthInput

                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: String(settingsRoot.backend.panelWidth)
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            clip: true
                            onTextEdited: {
                                var w = parseInt(text);
                                if (!isNaN(w) && w >= 460 && w <= 1600)
                                    settingsRoot.backend.updateSetting("panelWidth", w);

                            }
                            onEditingFinished: {
                                var w = parseInt(text);
                                if (isNaN(w) || w < 460)
                                    w = 460;

                                if (w > 1600)
                                    w = 1600;

                                settingsRoot.backend.updateSetting("panelWidth", w);
                                text = String(w);
                            }
                        }

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 6
                            color: panelPlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                            StyledText {
                                anchors.centerIn: parent
                                text: "+"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: panelPlusMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var next = Math.min(1600, settingsRoot.backend.panelWidth + 20);
                                    settingsRoot.backend.updateSetting("panelWidth", next);
                                    panelWidthInput.text = String(next);
                                }
                            }

                        }

                    }

                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    text: "Ширина дерева файлов (px)"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 4

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 6
                            color: sideMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                            StyledText {
                                anchors.centerIn: parent
                                text: "−"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: sideMinusMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var next = Math.max(60, settingsRoot.backend.sidebarWidth - 10);
                                    settingsRoot.backend.updateSetting("sidebarWidth", next);
                                    sidebarWidthInput.text = String(next);
                                }
                            }

                        }

                        TextInput {
                            id: sidebarWidthInput

                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: String(settingsRoot.backend.sidebarWidth)
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            clip: true
                            onTextEdited: {
                                var sw = parseInt(text);
                                if (!isNaN(sw) && sw >= 60 && sw <= 450)
                                    settingsRoot.backend.updateSetting("sidebarWidth", sw);

                            }
                            onEditingFinished: {
                                var sw = parseInt(text);
                                if (isNaN(sw) || sw < 120)
                                    sw = 60;

                                if (sw > 450)
                                    sw = 450;

                                settingsRoot.backend.updateSetting("sidebarWidth", sw);
                                text = String(sw);
                            }
                        }

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 6
                            color: sidePlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                            StyledText {
                                anchors.centerIn: parent
                                text: "+"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                id: sidePlusMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var next = Math.min(450, settingsRoot.backend.sidebarWidth + 10);
                                    settingsRoot.backend.updateSetting("sidebarWidth", next);
                                    sidebarWidthInput.text = String(next);
                                }
                            }

                        }

                    }

                }

            }

        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                text: "Свои команды (Название | команда)"
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StyledText {
                Layout.fillWidth: true
                text: "Доступны переменные: $VAULT (папка), $FILE (полный путь), $REL_PATH"
                font.pixelSize: Theme.fontSizeSmall - 1
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

            Rectangle {
                Layout.fillWidth: true
                height: 110
                radius: Theme.cornerRadius
                color: Theme.surfaceContainerHigh
                border.color: Theme.outlineVariant
                border.width: 1

                Flickable {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingS
                    clip: true
                    contentWidth: width
                    contentHeight: Math.max(height, customScriptsEdit.implicitHeight)

                    TextEdit {
                        id: customScriptsEdit

                        width: parent.width
                        text: settingsRoot.backend.rawCustomScripts
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.family: "monospace"
                        wrapMode: TextEdit.NoWrap
                        selectByMouse: true
                        onTextChanged: settingsRoot.backend.updateSetting("customScripts", text)
                    }

                }

            }

        }

        Rectangle {
            Layout.alignment: Qt.AlignRight
            width: 120
            height: 34
            radius: Theme.cornerRadius
            color: backBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.primary

            StyledText {
                anchors.centerIn: parent
                text: "Готово"
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.onPrimary
            }

            MouseArea {
                id: backBtnMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    settingsRoot.backend.updateSetting("vaultPath", vaultSettingInput.text.trim() || "~/Notes");
                    settingsRoot.backend.updateSetting("customScripts", customScriptsEdit.text);
                    settingsRoot.backend.updateSetting("noteNameTemplate", templateSettingInput.text.trim() || "Заметка_%Y-%m-%d_%H-%M-%S");
                    var w = parseInt(panelWidthInput.text);
                    if (!isNaN(w) && w >= 460 && w <= 1600)
                        settingsRoot.backend.updateSetting("panelWidth", w);

                    var sw = parseInt(sidebarWidthInput.text);
                    if (!isNaN(sw) && sw >= 50 && sw <= 450)
                        settingsRoot.backend.updateSetting("sidebarWidth", sw);

                    settingsRoot.closeRequested();
                }
            }

        }
        // Разделитель перед шпаргалкой

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Theme.spacingS
            height: 1
            color: Theme.outlineVariant
            opacity: 0.4
        }
        // Заголовок мини-справки по горячим клавишам

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingXS

            DIcon {
                name: "keyboard"
                size: 16
                color: Theme.primary
            }

            StyledText {
                text: "Шпаргалка по горячим клавишам"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }

        }
        // Карточка со списком всех хоткеев по категориям

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: helpCol.implicitHeight + Theme.spacingM * 2
            radius: Theme.cornerRadius
            color: Theme.surfaceContainerHigh
            border.color: Theme.outlineVariant
            border.width: 1

            ColumnLayout {
                id: helpCol

                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS

                Repeater {
                    model: [{
                        "cat": "Навигация и фокус",
                        "keys": "Ctrl + → / Ctrl + ←",
                        "desc": "Фокус в текст (просмотр/правка) или обратно в дерево"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + Tab / Alt + B",
                        "desc": "Скрыть или показать боковую панель дерева"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + 1 / Esc",
                        "desc": "Вернуть фокус в дерево файлов / закрыть всплывающие панели"
                    }, {
                        "cat": "",
                        "keys": "Alt + ← / Мышь Назад",
                        "desc": "Назад по истории открытых заметок"
                    }, {
                        "cat": "Режим просмотра и Vim",
                        "keys": "Insert / Ctrl + E",
                        "desc": "Переключить режим «Предпросмотр ↔ Редактирование»"
                    }, {
                        "cat": "",
                        "keys": "i (в просмотре)",
                        "desc": "Войти в режим редактирования"
                    }, {
                        "cat": "",
                        "keys": "↑ / ↓ или j / k (в просмотре)",
                        "desc": "Листать заметки в дереве вверх/вниз"
                    }, {
                        "cat": "",
                        "keys": "PageUp / PageDown / Пробел",
                        "desc": "Прокрутка длинного текста в просмотре и редакторе"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + ↑ / Ctrl + ↓",
                        "desc": "Плавная прокрутка текста в режиме просмотра"
                    }, {
                        "cat": "Файлы и папки",
                        "keys": "Ctrl + N",
                        "desc": "Создать новую заметку или папку (со слэшем в конце)"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + Shift + N",
                        "desc": "Быстрая заметка по шаблону имени"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + B",
                        "desc": "Поиск по названиям, содержимому и тегам"
                    }, {
                        "cat": "",
                        "keys": "F2",
                        "desc": "Переименовать текущую заметку или папку"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + Shift + M",
                        "desc": "Переместить заметку или папку в другую директорию"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + Shift + Del → Enter",
                        "desc": "Удалить текущую заметку (с подтверждением)"
                    }, {
                        "cat": "Редактор и окно",
                        "keys": "Ctrl + S",
                        "desc": "Принудительно сохранить заметку"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + M",
                        "desc": "Расширить окно на 80% экрана / вернуть размер"
                    }, {
                        "cat": "",
                        "keys": "[[ или {: (в тексте)",
                        "desc": "Автодополнение ссылок на другие заметки"
                    }, {
                        "cat": "",
                        "keys": "Ctrl + Клик по файлу",
                        "desc": "Вставить ссылку на заметку в позицию курсора"
                    }, {
                        "cat": "",
                        "keys": "Alt + Клик по ссылке",
                        "desc": "Перейти по внутренней [[ссылке]] или URL в просмотре"
                    }]

                    ColumnLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            visible: modelData.cat !== ""
                            Layout.topMargin: index === 0 ? 0 : Theme.spacingXS
                            text: modelData.cat
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: Font.DemiBold
                            color: Theme.primary
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spacingM

                            Rectangle {
                                Layout.preferredWidth: 185
                                height: 22
                                radius: Theme.cornerRadius * 0.5
                                color: Theme.surfaceContainerHighest
                                border.color: Theme.outlineVariant
                                border.width: 1

                                StyledText {
                                    anchors.centerIn: parent
                                    text: modelData.keys
                                    font.pixelSize: Theme.fontSizeSmall - 2
                                    font.family: "monospace"
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                }

                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modelData.desc
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceVariantText
                                wrapMode: Text.WordWrap
                            }

                        }

                    }

                }

            }

        }

    }

}
