#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
A_MaxHotkeysPerInterval := 200
;===================================================================
;CapsLock->中英文切换
CapsLock:: {
    ; 1. 按住 Shift
    Send "{LShift down}"
    Sleep 30
    ; 2. 按下 Alt
    Send "{LAlt down}"
    Sleep 30
    ; 4. 松开 Shift
    Send "{LShift up}" 
    Sleep 30    
    ; 3. 松开 Alt
    Send "{LAlt up}"
    Sleep 30
}
;===================================================================
TriggerScreenshot()
{
    Send "{LButton up}"
    SendEvent "{LCtrl up}{RCtrl up}{LAlt down}a{LAlt up}"
}

; 左 Alt + Space：按住左 Alt + 鼠标左键，用于 AltDrag 拖动窗口。
; 按住 Win 时不触发，避免形成 Win + Alt + Space 手势。
#HotIf !GetKeyState("LWin", "P") && !GetKeyState("RWin", "P")
<!Space::
{
    Send "{LAlt down}{LButton down}"
    KeyWait "Space"
    Send "{LButton up}{LAlt up}"
}
#HotIf

; 左 Alt + 左 Win：按住左 Alt + 鼠标右键，用于 AltDrag 缩放窗口。
<!LWin::
{
    Send "{LAlt down}{RButton down}"
    KeyWait "LWin"
    Send "{RButton up}{LAlt up}"
}

; 按住左 Alt 时，Ctrl + C 转换为左 Alt + A，触发截图快捷键。
#HotIf GetKeyState("LAlt", "P")
*<^c::
*>^c::
{
    TriggerScreenshot()
}
#HotIf

; 左 Ctrl + 左 Alt：按住鼠标左键。
<!LCtrl::
<^LAlt::
{
    Loop 1 {
        if GetKeyState("c", "P") {
            TriggerScreenshot()
            return
        }
        Sleep 10
    }

    Send "{LButton down}"
    while GetKeyState("LAlt", "P") && GetKeyState("LCtrl", "P") {
        if GetKeyState("c", "P") {
            TriggerScreenshot()
            return
        }
        Sleep 10
    }
    Send "{LButton up}"
}

;===================================================================
; 中键手势：按住中键+滚轮上滚 -> 任务视图，按住中键+滚轮下滚 -> 显示桌面
; 并在任务视图中防止按住中键滚动时误关窗口

global isWinDActive := false           ; 是否处于显示桌面状态
global lastTrigger := 0                ; 上一次成功触发手势的时间戳
cooldown := 300                        ; 两次手势之间的冷却时间（毫秒）
global upScrollCount := 0              ; 当前连续上滚滚轮次数
global downScrollCount := 0            ; 当前连续下滚滚轮次数
global upScrollThreshold := 3          ; 上滚触发阈值
global downScrollThreshold := 2        ; 下滚触发阈值
global blockMButtonUntil := 0          ; 短期完全屏蔽中键的截止时间（毫秒级）
global pendingMButton := false         ; 任务视图下中键已按下、等待抬起
global wheelScrolled := false          ; 任务视图下本次按住中键期间是否滚动过

SetTimer(CheckWindowState, 200)        ; 定时检查是否离开了显示桌面

; 检测当前窗口类型，当不在桌面时重置 isWinDActive
CheckWindowState() {
    global isWinDActive
    if (isWinDActive) {
        try {
            activeClass := WinGetClass("A")
            if (activeClass != "WorkerW" && activeClass != "Progman" && activeClass != "XamlExplorerHostIslandWindow")
                isWinDActive := false
        }
    }
}

; 向上手势：打开任务视图，或从桌面切回上一个应用
GestureUp() {
    global isWinDActive, blockMButtonUntil
    if WinActive("ahk_class XamlExplorerHostIslandWindow")   ; 已在任务视图则不处理
        return
    if (isWinDActive) {
        Send("#d")
        isWinDActive := false
    } else {
        Send("#{Tab}")
        blockMButtonUntil := A_TickCount + 300               ; 弹出后短暂屏蔽中键，防松键抖动
    }
}

; 向下手势：显示桌面，或在任务视图中切回上一个应用
GestureDown() {
    global isWinDActive
    if WinActive("ahk_class XamlExplorerHostIslandWindow") {
        Send("#{Tab}")
    } else if (isWinDActive) {
        return
    } else {
        Send("#d")
        isWinDActive := true
    }
}

; 按住中键时，滚轮滚动触发
#HotIf GetKeyState("MButton", "P")

WheelUp::
{
    global lastTrigger, cooldown, upScrollCount, downScrollCount, upScrollThreshold, wheelScrolled
    if WinActive("ahk_class XamlExplorerHostIslandWindow")   ; 任务视图内标记滚动
        wheelScrolled := true
    upScrollCount += 1
    if (upScrollCount >= upScrollThreshold && A_TickCount - lastTrigger > cooldown) {
        lastTrigger := A_TickCount
        upScrollCount := 0
        GestureUp()
    }
}

WheelDown::
{
    global lastTrigger, cooldown, upScrollCount, downScrollCount, downScrollThreshold, wheelScrolled
    if WinActive("ahk_class XamlExplorerHostIslandWindow")   ; 任务视图内标记滚动
        wheelScrolled := true
    downScrollCount += 1
    if (downScrollCount >= downScrollThreshold && A_TickCount - lastTrigger > cooldown) {
        lastTrigger := A_TickCount
        downScrollCount := 0
        GestureDown()
    }
}

#HotIf

; 短期完全屏蔽中键（非任务视图下有效）
#HotIf (blockMButtonUntil > A_TickCount)
MButton::return
#HotIf

; 任务视图下的防误触：按下中键不立即点击，等到抬起时再决定
#HotIf WinActive("ahk_class XamlExplorerHostIslandWindow")

MButton::
{
    global blockMButtonUntil, pendingMButton, wheelScrolled
    if (blockMButtonUntil > A_TickCount)
        return                               ; 屏蔽期内忽略
    pendingMButton := true                   ; 记录“按下等待抬起”
    wheelScrolled := false                   ; 重置滚动标记
    return
}

MButton Up::
{
    global pendingMButton, wheelScrolled, blockMButtonUntil
    if (blockMButtonUntil > A_TickCount) {
        pendingMButton := false              ; 屏蔽期内放弃本次点击
        wheelScrolled := false
        return
    }
    if (pendingMButton && !wheelScrolled)
        Send "{MButton}"                     ; 无滚动 → 真正触发中键（关闭窗口）
    pendingMButton := false
    wheelScrolled := false
    return
}

#HotIf
;===================================================================