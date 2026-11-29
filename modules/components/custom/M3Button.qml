import QtQuick
import QtQuick.Templates as T
import qs.modules.utils
import qs.modules.settings
import qs.modules.components.custom

T.Control {
    id: root

    property alias color: container.color
    property alias radius: container.radius
    property alias border: container.border
    property alias topLeftRadius: container.topLeftRadius
    property alias topRightRadius: container.topRightRadius
    property alias bottomLeftRadius: container.bottomLeftRadius
    property alias bottomRightRadius: container.bottomRightRadius
    property bool _keyboardDown: false
    readonly property bool down: ripple.pressed || _keyboardDown
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    enabled: enabledButton
    Accessible.role: Accessible.Button
    Accessible.name: label !== "" ? label : tip !== "" ? tip : icon
    Keys.onPressed: event => {
        if (!event.isAutoRepeat && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            _keyboardDown = true
            ripple.trigger(width / 2, height / 2)
            event.accepted = true
        }
    }
    Keys.onReleased: event => {
        if (!event.isAutoRepeat && _keyboardDown && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            _keyboardDown = false
            clicked()
            event.accepted = true
        }
    }
    onActiveFocusChanged: if (!activeFocus) _keyboardDown = false

    // "xsmall" | "small" | "medium" | "large" | "xlarge"
    property string size: "small"
    // "filled" | "tonal" | "outlined" | "text" | "elevated"
    property string variant: "filled"
    // "primary" | "secondary" | "tertiary" | "error"
    property string tone: "primary"
    // Object exposing the Colors roles; null reads the Colors singleton
    property var colors: null
    // false: pill (CornerFull).  true: square-ish (CornerMedium/Large).
    property bool square: false
    property bool toggled: false
    property bool enabledButton: true
    property string tip: ""

    property string icon: ""
    property string label: ""
    property int iconFill: toggled ? 1 : 0
    // Replaces the icon while set (loader, checkbox, ...)
    property Component leadingComponent: null

    signal clicked
    signal rightClicked

    readonly property var _spec: ({
        "xsmall": { h: 32,  pad: 12, gap: 8,  icon: 20, text: 12, sq: 12, press: 8  },
        "small":  { h: 40,  pad: 16, gap: 8,  icon: 20, text: 14, sq: 12, press: 8  },
        "medium": { h: 56,  pad: 24, gap: 8,  icon: 24, text: 16, sq: 16, press: 12 },
        "large":  { h: 96,  pad: 48, gap: 12, icon: 32, text: 24, sq: 28, press: 16 },
        "xlarge": { h: 136, pad: 64, gap: 16, icon: 40, text: 32, sq: 28, press: 20 }
    })
    readonly property var s: _spec[size] !== undefined ? _spec[size] : _spec["small"]

    readonly property bool _hasIcon:    icon !== ""
    readonly property bool _hasLabel:   label !== ""
    readonly property bool _hasLeading: leadingComponent !== null

    implicitHeight: s.h
    implicitWidth: Math.max(s.h,
        s.pad * 2
        + (_hasLeading ? _leading.implicitWidth : _hasIcon ? _icon.implicitWidth : 0)
        + ((_hasLeading || _hasIcon) && _hasLabel ? s.gap : 0)
        + (_hasLabel ? _label.implicitWidth : 0))

    // Shape morph: round ⇄ square, and a tighter corner while pressed.
    // Corners bind one by one so a split button can override its inner corners.
    property real _corner: down ? s.press : (square ? s.sq : height / 2)
    Behavior on _corner {
        NumberAnimation {
            duration: M3Motion.container.radiusDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.container.curve
        }
    }
    topLeftRadius: root._corner
    topRightRadius: root._corner
    bottomLeftRadius: root._corner
    bottomRightRadius: root._corner

    readonly property var _roles: ({
        primary:   { fill: "primary",   on: "primaryText",   tonal: "surfaceContainerHighest", onTonal: "surfaceText",           outlined: "surfaceText" },
        secondary: { fill: "secondary", on: "secondaryText", tonal: "secondaryContainer",      onTonal: "secondaryContainerText", outlined: "secondary" },
        tertiary:  { fill: "tertiary",  on: "tertiaryText",  tonal: "tertiaryContainer",       onTonal: "tertiaryContainerText",  outlined: "tertiary"  },
        error:     { fill: "error",     on: "errorText",     tonal: "errorContainer",          onTonal: "errorContainerText",     outlined: "error"     }
    })
    readonly property var _role: _roles[tone] ?? _roles.primary

    function _c(role) {
        if (colors) {
            const v = colors[role];
            if (v !== undefined)
                return v;
            if (role === "surfaceText" && colors.text !== undefined)
                return colors.text;
            if (role === "surfaceContainerHighest" && (colors.containerHighest !== undefined || colors.containerHigh !== undefined))
                return colors.containerHighest !== undefined ? colors.containerHighest : colors.containerHigh;
            if (role === "surfaceContainerHigh" && colors.containerHigh !== undefined)
                return colors.containerHigh;
            if (role === "surfaceContainerLow" && (colors.containerLow !== undefined || colors.container !== undefined))
                return colors.containerLow !== undefined ? colors.containerLow : colors.container;
            if (role === "outline" && (colors.outline !== undefined || colors.outlineVariant !== undefined))
                return colors.outline !== undefined ? colors.outline : colors.outlineVariant;
        }
        return Colors[role];
    }

    readonly property color _container: {
        const r = root._role;
        if (!root.enabledButton)
            return Qt.alpha(root._c("surfaceText"), 0.12);
        switch (root.variant) {
        case "tonal":    return root.toggled ? root._c(r.fill) : root._c(r.tonal);
        case "outlined": return root.toggled ? root._c(r.fill) : "transparent";
        case "text":     return root.toggled ? root._c(r.fill) : "transparent";
        case "elevated": return root._c("surfaceContainerLow");
        default:         return root._c(r.fill);
        }
    }
    readonly property color _on_container: {
        const r = root._role;
        if (!root.enabledButton)
            return Qt.alpha(root._c("surfaceText"), 0.38);
        switch (root.variant) {
        case "tonal":    return root.toggled ? root._c(r.on) : root._c(r.onTonal);
        case "outlined": return root.toggled ? root._c(r.on) : root._c(r.outlined);
        case "text":     return root.toggled ? root._c(r.on) : root._c(r.fill);
        case "elevated": return root._c(r.fill);
        default:         return root._c(r.on);
        }
    }

    color: _container
    Behavior on color { ColorAnimation { duration: M3Motion.effects.fastDuration } }

    border.width: variant === "outlined" && !toggled ? 1 : 0
    border.color: enabledButton ? _c("outline") : Qt.alpha(_c("outline"), 0.4)

    opacity: enabledButton ? 1 : 0.6

    contentItem: Item {
        Row {
            anchors.centerIn: parent
            spacing: (_hasLeading || _hasIcon) && _hasLabel ? root.s.gap : 0

            Loader {
                id: _leading
                visible: root._hasLeading
                active: visible
                sourceComponent: root.leadingComponent
                anchors.verticalCenter: parent.verticalCenter
            }

            MaterialIconSymbol {
                id: _icon
                visible: root._hasIcon && !root._hasLeading
                anchors.verticalCenter: parent.verticalCenter
                content: root.icon
                iconSize: root.s.icon
                fill: root.iconFill
                customColor: root._on_container
                Behavior on fill { NumberAnimation { duration: M3Motion.effects.defaultDuration } }
            }

            CustomText {
                id: _label
                visible: root._hasLabel
                anchors.verticalCenter: parent.verticalCenter
                content: root.label
                size: root.s.text
                customColor: root._on_container
            }
        }
    }

    background: Rectangle {
        id: container

        Rectangle {
            anchors.fill: parent
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
            color: root.hovered || root.visualFocus ? Qt.alpha(root._on_container, 0.08) : "transparent"
            Behavior on color { ColorAnimation { duration: M3Motion.effects.fastDuration } }
        }
    }

    RippleEffect {
        id: ripple
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        enabled: root.enabled
        hoverColor: "transparent"
        rippleColor: Qt.alpha(root._on_container, 0.20)
        onClicked: root.clicked()
        onRightClicked: root.rightClicked()
    }

    CustomToolTip { content: root.tip; visible: root.tip !== "" && root.hovered && !root.down }
}
