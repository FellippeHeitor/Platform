' Takes the store screenshots of the disco levels (native only): solves each
' level with the level checker's search, replays the winning run through the
' real game loop, and saves the frames asked for.
'   ./shots /folder/for/the/images            the ones in shotList
'   ./shots /folder/for/the/images 60         one every 60 ticks, to choose from
' Build from the QB64-PE folder:  ./qb64pe -x /path/to/tools/shots.bas -o shots
$Let ART = 1
'$Include:'../mrJumpS.bas'

Sub makeArt
    Dim lv As Long, n As Long, t As Long, every As Long, failX As Single, img As Long, f As String
    ReDim path(0) As _Byte
    every = Val(Command$(2))
    For lv = levelCount - 2 To levelCount
        headless = FALSE
        loadLevel lv
        headless = TRUE ' no sounds, and leave the progress log alone
        If searchLevel(path(), n, failX) = 1 Then
            deathPending = FALSE: markX = -1: levelDeaths = 0: attempt = 0
            resetAttempt
            t = 0
            Do While gameState = ST_PLAY
                If teleT = 0 Then t = t + 1
                If t <= n Then updateGame -path(t) Else updateGame 0
                f = ""
                If every > 0 Then
                    If stateTicks Mod every = 0 Then f = "L" + LTrim$(Str$(lv)) + "-" + Right$("0000" + LTrim$(Str$(stateTicks)), 5)
                Else
                    f = shotList$(lv, stateTicks)
                End If
                If f <> "" And gameState = ST_PLAY Then
                    _Dest 0
                    render
                    img = _CopyImage(0)
                    _SaveImage Command$(1) + "/" + f + ".png", img
                    _FreeImage img
                End If
            Loop
        End If
    Next
    System
End Sub

Function shotList$ (lv As Long, t As Long)
    Select Case lv * 10000 + t
        Case 150720: shotList$ = "09-mirror-ball"
        Case 160720: shotList$ = "10-two-left-feet"
        Case 170540: shotList$ = "11-last-dance"
        Case Else: shotList$ = ""
    End Select
End Function

'$Include:'solver.bm'
