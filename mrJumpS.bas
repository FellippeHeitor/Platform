' One-button auto-runner engine.
' Runs in QB64-PE and in QBJS (no QBJS-specific code needed).
'
' Hold to jump higher, tap for a short hop. Levels are hand-made and fixed,
' so every attempt is the same course: learn it, die, retry.
'
' Controls: SPACE / mouse button / touch = jump, R = restart attempt,
'           M = mute, ESC = back to title (ESC on title quits)
'
' Level check (native only): compile levelcheck.bas, which includes this
' file with HEADLESS set plus tools/solver.bm, and proves every level can be
' beaten by searching all button timings through the same physics code.

Option _Explicit

Const TRUE = -1
Const FALSE = 0

Const SW = 800
Const SH = 450
Const TILE = 25
Const ROWS = 18
Const WATER_Y = 438

' tile codes
Const T_EMPTY = 0
Const T_GROUND = 1
Const T_PLANK = 2
Const T_SPIKE = 3
Const T_SPIKEDOWN = 4
Const T_LAVA = 5
Const T_GEM = 6
Const T_TOGGLEA = 7
Const T_TOGGLEB = 8
Const T_SWITCH = 9
Const T_BARRIER = 10
Const T_TELEIN = 11
Const T_TELEOUT = 12
Const T_JET = 13
Const T_WINGS = 14
Const T_NORMAL = 15
Const T_GOAL = 16
Const T_FUEL = 17
Const T_CROC = 18 ' crocodile, two tiles: the head (right) is always safe, the snout only while shut
Const T_VINE = 19 ' where a swinging vine hangs from
Const T_PAD = 20 ' bounce pad, flush with the floor: launches whatever touches its top

' hero modes
Const MODE_RUN = 0
Const MODE_JET = 1
Const MODE_WINGS = 2

' physics, per 1/60 s tick
Const STEP_DT = 1 / 60
Const RUN_SPEED = 4
Const GRAVITY = 0.6
Const JUMP_V = 10.2
Const CUT_V = 4
Const PAD_V = 13 ' launch off a bounce pad
Const PAD_HOLD_V = 16 ' the same with the button held on contact
Const PAD_LATE = 8 ' ticks after the bounce when a press still makes it a high one
Const AIR_JUMP_V = 9
Const MAX_FALL = 12
Const JET_THRUST = 0.8 ' upward push per tick while the button is held
Const JET_MAX_UP = 5.5
Const JET_MAX_FALL = 7
Const JET_GRAVITY = 0.35
Const COYOTE_TICKS = 5
Const BUFFER_TICKS = 7
Const STEP_TOL = 7
Const HERO_W = 14
Const HERO_H = 20
Const TOGGLE_TICKS = 50
Const DISCO = 5 ' the first disco theme; it and later ones run in time with their song:
Const BEAT_TICKS = 28.8 ' 125 beats a minute, so 115.2 pixels of running per beat
Const DROP_BEAT = 24 ' Mirror Ball: when the kick drum comes in, and the lights with it
Const CUT_BEAT = 71.25 ' the song holds its breath here, until
Const VERSE_BEAT = 72 ' the verse, which is where the goal is
Const STOP_BEAT = 60 ' the other two: the drums stop here, and the lights go out, until
Const BACK_BEAT = 64 ' they come back
Const LAST_THEME = 7
Const ALT_DISCO = FALSE ' TRUE: the disco levels play the other song, in sfx/alt (same length and beats)
Const MAX_GEMS = 30 ' one-time pickups (diamonds, fuel cans, power-ups) per level
Const JET_FUEL = 150 ' ticks of thrust in a fresh jetpack (2.5 s held)
Const FUEL_CAN = 75 ' ticks of thrust added by a fuel can
Const WING_TICKS = 150 ' how long wings last (2.5 s)
Const VINE_LEN = 150 ' vine length, pixels
Const VINE_AMP = 0.7 ' swing amplitude, radians
Const VINE_PERIOD = 150 ' ticks per full swing (all vines swing together)
Const VINE_COOL = 15 ' ticks after letting go before a vine can be caught again
Const LIQUID_TOP = 6 ' top rows of a lava or tar pool, drawn moving each frame
Const VINE_EASE = .05 ' how quickly a let-go vine's swing speed follows its target
Const MAX_VINES = 20
Const CROC_PERIOD = 120 ' crocodiles snap together: jaws shut, then open
Const CROC_OPEN_AT = 80 ' jaws dangerous from this tick of the cycle on
Const BOUGH_X = 34, BOUGH_Y = 192 ' where a vine's anchor is in its branch sprite
' (tall enough that the branch starts above the screen for anchors down to row 7)

' death causes
Const DIE_NONE = 0
Const DIE_CRASH = 1
Const DIE_SPIKE = 2
Const DIE_LAVA = 3
Const DIE_WATER = 4
Const DIE_CROC = 5
Const DIE_TIME = 6 ' free move: the countdown ran out

' simulation events, for effects and sound (bit flags)
Const EV_JUMP = 1
Const EV_AIRJUMP = 2
Const EV_LAND = 4
Const EV_GEM = 8
Const EV_SWITCH = 16
Const EV_TELEPORT = 32
Const EV_MODE = 64
Const EV_FLAP = 128
Const EV_FUEL = 256
Const EV_EMPTY = 512 ' jetpack out of fuel
Const EV_WINGSOFF = 1024 ' wings worn off
Const EV_DROP = 2048 ' landed with a jetpack, which drops it
Const EV_GRAB = 4096 ' caught a vine
Const EV_LETGO = 8192 ' let go of a vine
Const EV_BOUNCE = 16384 ' launched by a bounce pad
Const EV_BIGBOUNCE = 32768 ' ... with the button held (set as well as EV_BOUNCE)

' sound effects (files in sfx/, see makeSoundIfMissing)
Const SFX_JUMP = 1
Const SFX_AIRJUMP = 2
Const SFX_FLAP = 3
Const SFX_GEM = 4
Const SFX_SWITCH = 5
Const SFX_TELEPORT = 6
Const SFX_MODE = 7
Const SFX_DIE = 8
Const SFX_WIN = 9
Const SFX_ARRIVE = 10
Const SFX_STAR = 11 ' 11 .. 18: one per combo step, rising
Const SFX_VINE = 19 ' caught a vine: a little jungle yell
Const SFX_BOUNCE = 20
Const SFX_BIGBOUNCE = 21

' glow sprite colours
Const GLOW_CYAN = 1
Const GLOW_ORANGE = 2
Const GLOW_GREEN = 3
Const GLOW_BLUE = 4
Const GLOW_PURPLE = 5
Const GLOW_YELLOW = 6

' presentation timings, in ticks
Const TELE_TICKS = 42 ' teleport: beam out, camera glides, beam in
Const POP_TICKS = 90 ' pickup label

' game states
Const ST_TITLE = 0
Const ST_PLAY = 1
Const ST_DEAD = 2
Const ST_WON = 3
Const ST_END = 4

Type HeroState
    x As Single
    y As Single
    yv As Single
    airJumps As Long
    mode As Long
    grounded As Long
    coyote As Long
    buffer As Long
    heldPrev As Long
    jumping As Long
    openMask As Long ' bit n set = switch n pressed, its barriers open
    gemMask As Long
    alive As Long
    won As Long
    cause As Long
    fuel As Long
    wingTicks As Long
    powerUsed As Long ' the worn jetpack or wings have been used (see touchTiles)
    thrust As Long
    xv As Single ' free-move mode only
    facing As Long ' 1 right, -1 left
    vine As Long ' vine being held (index into vineAX/vineAY), 0 = none
    vineCool As Long ' ticks until a vine can be caught again
    vineT As Single ' the held vine's own swing tick (it keeps swinging while the world waits)
    relVine As Long ' vine just let go of, easing back into step with the others (0 = none)
    relOff As Single ' its swing tick minus the world's (see easeVine)
    relSpd As Single ' how fast its swing tick runs, in ticks per tick
    clock As Single ' world time: what drives crocs, toggles and the other vines (see simStep)
    padTicks As Long ' ticks left to press for a high bounce (see PAD_LATE)
    back As Single ' how far behind the furthest point reached, in ticks of running
End Type

Type Theme
    skyTop As _Unsigned Long
    skyBottom As _Unsigned Long
    hillFar As _Unsigned Long
    hillNear As _Unsigned Long
    ground As _Unsigned Long
    groundDark As _Unsigned Long
    grass As _Unsigned Long
    water As _Unsigned Long
    stars As Long
    hotSea As Long
    jungle As Long ' tree trunks instead of hills, tar instead of lava
    disco As Long ' a night club: see bakeDisco, drawDisco and drawDanceFloor
End Type

Type Particle
    x As Single
    y As Single
    xv As Single
    yv As Single
    life As Single
    maxLife As Single
    size As Single
    c As _Unsigned Long
End Type

Type Cloud
    x As Single
    y As Single
    w As Single
    speed As Single
End Type

' level
Dim Shared levelCount As Long, levelNum As Long, levelName As String
Dim Shared levelTheme As Long, levelCols As Long
ReDim Shared tiles(0, 0) As Long, gemIndex(0, 0) As Long
ReDim Shared teleCol(0, 0) As Long, teleRow(0, 0) As Long
Dim Shared startX As Single, startY As Single, goalX As Single, goalRow As Long
Dim Shared hero As HeroState, simTick As Long, simEvents As Long
Dim Shared worldTick As Long ' world time during the current simStep (see simStep)
Dim Shared headless As Long
' power-up amounts; variables so the level checker can test smaller budgets
Dim Shared jetFuelFull As Long, fuelCanAmt As Long, wingFull As Long
' extra pixels around the hero for walls, ceilings and hazards; always 0 in
' the game, the level checker raises it to measure how much room a level has
Dim Shared clearance As Single
' free-move mode (F on the title): walk left/right yourself, walls only block.
' A toy for playing around; the levels are designed for auto-running.
Dim Shared freeMove As Long, moveDir As Long, doorPress As Long
' Free move is played for score against the clock: a countdown per level
' (running out ends the attempt), stars to collect, chained for a combo,
' and points for the time left at the goal. None of it touches simStep, so
' the level checker doesn't see it.
Const MAX_STARS = 150
Const STAR_PTS = 10 ' times the combo
Const COMBO_TICKS = 80 ' to grab the next star and keep the combo going
Const COMBO_MAX = 8
Const ALL_STARS_BONUS = 500
Const STAR_GAP = 7 ' fewest columns between stars (an arc's 3 count as one)
Dim Shared starX(1 To MAX_STARS) As Single, starY(1 To MAX_STARS) As Single
Dim Shared starTaken(1 To MAX_STARS) As Long, nStars As Long, starsGot As Long
Dim Shared score As Long, combo As Long, comboTicks As Long
Dim Shared timeLimit As Long, timeLeft As Long ' ticks
Dim Shared timeBonus As Long, allBonus As Long, bestScore(1 To 99) As Long, newBest As Long
Const FLOATS = 12 ' "+30" labels rising from collected stars
Dim Shared floatX(1 To FLOATS) As Single, floatY(1 To FLOATS) As Single
Dim Shared floatT(1 To FLOATS) As String, floatLife(1 To FLOATS) As Long, floatNext As Long
Dim Shared sprStar As Long
Dim Shared sprPad As Long, padC As Long, padR As Long, padFrame As Long ' last pad hit, and when
Dim Shared padLearned As Long ' has made a high bounce, so no more hints

' presentation
Dim Shared themes(0 To LAST_THEME) As Theme, th As Theme
Dim Shared levelImg As Long, skyImg As Long, farImg As Long, nearImg As Long
Const HERO_SQ = 7 ' squash steps per pose, -0.6 .. 0.6
Dim Shared heroImg(0 To 9 * HERO_SQ - 1) As Long, sprPack As Long
Dim Shared sprSpikeUp As Long, sprSpikeDown As Long, sprGem As Long, sprPortal As Long
Dim Shared sprJet As Long, sprFlame As Long, sprWingsBody As Long, sprWingL As Long, sprWingR As Long
Dim Shared sprCroc(0 To 2) As Long, sprLeaf As Long, sprClump As Long
Dim Shared sprFoot As Long, sprSwitchOn As Long, sprSwitchOff As Long, sprBarrier As Long, sprFuel As Long, glow(1 To 6) As Long
Dim Shared accR As Single, accG As Single, accB As Single, accA As Single
Dim Shared polyX(1 To 8) As Single, polyY(1 To 8) As Single, polyN As Long, polyOrient As Single
Dim Shared particles(1 To 300) As Particle
Dim Shared clouds(1 To 8) As Cloud
Dim Shared camX As Single, shake As Single, squash As Single, frameCount As Long
Dim Shared covScale As Single ' pixels per sprite unit while drawing a sprite (see cov)
Const HERO_PAD = 4 ' margin around a big hero sprite (see makeHeroFrame)
' loading screen and intro (see showLoading, playIntro)
Const BIG_SC = 6 ' the big hero: pixels per sprite unit
Const BIG_ROW0 = (HERO_PAD + 8) * BIG_SC ' rows of the big hero that have
Const BIG_ROW1 = (HERO_PAD + 30) * BIG_SC ' anything in them
Const BIG_FEET = 290 ' screen y of the big hero's feet
Const LOAD_STEPS = 42 ' loadTick calls before the game is ready
Const LOAD_MIN = .9 ' seconds the big hero takes to paint, at the least
Const INTRO_LEN = 1.9 ' seconds
Dim Shared bigIdle As Long, bigRise As Long, loadDone As Long, paintedRows As Long
Dim Shared loadStart As Double, loading As Long
Dim Shared gameState As Long, stateTicks As Long, muted As Long
Dim Shared deathsTotal As Long, levelDeaths As Long, attempt As Long
Dim Shared bestPct(1 To 99) As Long, lastPct As Long, deathCause As Long
Const SND_RATE = 22050 ' sample rate of the generated sounds
Dim Shared titleLevel As Long, sounds(1 To 21) As Long
Dim Shared music(0 To LAST_THEME) As Long ' one looping tune per theme (see makeMusicIfMissing)
Dim Shared tuneRestart As Long ' the disco song must start over with the attempt
Dim Shared discoTicks As Long ' since the disco song started (see discoBeat)
Const BEAM_W = 300, BEAM_H = 400
Const BALL_R = 36, BALL_FRAMES = 16
Const EQ_W = 40, EQ_H = 240 ' an equalizer bar, with its gap
Dim Shared beamImg(0 To 3, 0 To 4) As Long ' colour, angle
Dim Shared ballImg(0 To BALL_FRAMES - 1) As Long, eqImg As Long, spotImg As Long
Dim Shared victorySong As Long ' played once on winning a level (see makeVictoryIfMissing)
Dim Shared popText As String, popHint As String, popLife As Long, popColor As _Unsigned Long
Dim Shared teleT As Long, teleFromX As Single, teleFromY As Single
Dim Shared teleCamFrom As Single, teleCamTo As Single
Const TEXT_CACHE = 16
' vines: anchor points (top of the rope) of the current level
Dim Shared vineAX(1 To MAX_VINES) As Single, vineAY(1 To MAX_VINES) As Single, nVines As Long
' where the previous attempt ended, shown as a dotted line (-1 = none)
Dim Shared markX As Single, markPct As Long, deathX As Single, deathPending As Long
' progress log: levels reached and best %, by level name (see loadProgress)
Dim Shared progressFile As String ' where the progress log is kept (see useDataFolder)
progressFile = "leapline.log"
ReDim Shared levelNames(1 To 1) As String
Dim Shared progName(1 To 99) As String, progBest(1 To 99) As Long, progCount As Long
Dim Shared progScore(1 To 99) As Long
Dim Shared textKey(1 To TEXT_CACHE) As String, textImg(1 To TEXT_CACHE) As Long, textNext As Long
Dim Shared glyphOn(32 To 126, 0 To 7, 0 To 15) As Long, glyphsRead As Long ' see readGlyphs

Randomize Timer
jetFuelFull = JET_FUEL: fuelCanAmt = FUEL_CAN: wingFull = WING_TICKS
covScale = 1
countLevels

$If HEADLESS = 1 Then
    runLevelCheck ' see levelcheck.bas
$End If

$If WEB Then
$Else
    useDataFolder
$End If
Screen _NewImage(SW, SH, 32)
_Title "Leap Line"
' The program's icon, made from itch/art/icon.png by tools/icon.sh. (QBJS has no
' _Icon, and the level checker and tools/art.bas don't need one. One chain of
' $ElseIfs, as QBJS can't nest them.)
$If WEB Then
$ElseIf HEADLESS = 1 Then
$ElseIf ART = 1 Then
$ElseIf MACOSX Then
    $ExeIcon:'./itch/art/icon.icns'
    _Icon
$Else
    $ExeIcon:'./itch/art/icon.ico'
    _Icon
$End If
' the loading screen paints the big hero as the steps below call loadTick
bigIdle = heroCanvas(BIG_SC)
_Dest 0
paintedRows = BIG_ROW0
loadStart = Timer(.001)
loading = TRUE
showLoading 0
initThemes
initHeroSprites ' 9 ticks
initSprites
loadTick
$If ART = 1 Then
    makeArt ' see tools/art.bas
$End If
bigRise = makeHeroFrame(6, -.3, BIG_SC)
rawWrites bigRise, FALSE
loadTick
loadSounds ' 30 ticks
loadProgress
seedProgress Command$
titleLevel = 1
loadLevel titleLevel
loadTick
Do While paintedRows < BIG_ROW1 ' all loaded: finish painting, if it's still going
    showLoading 1
Loop
loading = FALSE
playIntro
gameState = ST_TITLE

Dim held As Long, heldFrame As Long, pressLatch As Long, k As Long, upPrev As Long, doorLatch As Long
Dim lastTime As Double, now As Double, acc As Double, dt As Double
lastTime = Timer(.001)

Do
    ' input: any of space, mouse button or touch. Latch presses so a tap that
    ' starts and ends between two physics ticks is still seen.
    While _MouseInput: Wend
    heldFrame = (_MouseButton(1) <> 0) Or _KeyDown(32)
    moveDir = 0
    If freeMove Then
        ' up / W: enter a portal (latched, like jump presses)
        If _KeyDown(18432) Or _KeyDown(119) Or _KeyDown(87) Then
            If Not upPrev Then doorLatch = TRUE
            upPrev = TRUE
        Else
            upPrev = FALSE
        End If
        If _KeyDown(19200) Or _KeyDown(97) Or _KeyDown(65) Then moveDir = moveDir - 1
        If _KeyDown(19712) Or _KeyDown(100) Or _KeyDown(68) Then moveDir = moveDir + 1
    End If
    If heldFrame Then pressLatch = TRUE

    k = _KeyHit
    Select Case k
        Case 27
            ' (in a browser there's nothing to quit to, so there ESC just stays on the title)
$If WEB Then
$Else
            If gameState = ST_TITLE Then System
$End If
            gameState = ST_TITLE
            loadLevel titleLevel
        Case 70, 102 ' F
            If gameState = ST_TITLE Then freeMove = Not freeMove
        Case 77, 109 ' M
            muted = Not muted
        Case 82, 114 ' R
            If gameState = ST_PLAY Or gameState = ST_DEAD Then resetAttempt
        Case 19200 ' left
            If gameState = ST_TITLE Then pickLevel -1
        Case 19712 ' right
            If gameState = ST_TITLE Then pickLevel 1
    End Select

    now = Timer(.001)
    dt = now - lastTime
    If dt < 0 Then dt = dt + 86400 ' midnight
    If dt > .25 Then dt = .25
    lastTime = now
    acc = acc + dt

    Do While acc >= STEP_DT
        held = heldFrame Or pressLatch
        pressLatch = FALSE
        doorPress = doorLatch: doorLatch = FALSE
        updateGame held
        doorPress = FALSE
        acc = acc - STEP_DT
    Loop

    updateMusic
    render
    _Display
    _Limit 120
Loop

'=============================================================================
' LEVEL DATA
'=============================================================================
' Level data: count, then per level: name, theme (0 meadow, 1 dusk, 2 desert,
' 3 night, 4 jungle, 5 to 7 disco), 18 rows (top to bottom).
' . empty  # ground  = plank (one-way)  ^ spike  v hanging spike  L lava
' * diamond (air jump)  F fuel can (+flaps for a jetpack)  T/t alternating spikes
' S switch  B barrier
' O teleporter  o teleporter exit  J jetpack  W wings  N back to normal
' P bounce pad (set into the floor)
' CC crocodile, two tiles (stand on its jaws while they're shut)  V vine hangs from here
' @ start  G goal
Data 17
Data "First Steps",0
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "......................................................................................................................................................................."
Data "................................................................................................####........................###........................................"
Data "................................#######...........................###.....................##########........................###........................................"
Data "...@....................###############...########................###...........########..################...######....########......................G................."
Data "##############..#######################...##############...#################....########..################...######....##############....##############################"
Data "##############..#######################...##############...#################....########..################...######....##############....##############################"
Data "Sharp Ideas",0
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "....................................................................................................................................................................."
Data "................................................................^..............................................................^....^................................"
Data ".............................................................######..........................................................##########.............................."
Data ".............................................................vvvvvv..........................................................vvvvvvvvvv.............................."
Data "...........................................................................................................^^........................................................"
Data "...........................................^......................................^....^.......#####...##########...................................................."
Data "...@...............^........^^.......##########...^^^...........................#########......#####...##########.^................................G................."
Data "##################################...########################################...####################...##############################################################"
Data "##################################...########################################...####################...##############################################################"
Data "Spring Loaded",0
Data "...................................................................................................................."
Data "...................................................................................................................."
Data "...................................................................................................................."
Data "...................................................................................................................."
Data ".............................................................###...................................................."
Data ".............................................................vvv...................................................."
Data "...................................................................................................................."
Data "...................................................................................................................."
Data "...................................................................................................................."
Data "...................................................................................................................."
Data ".......................................##########..................................................................."
Data ".......................................##########..................................................................."
Data "...................##########..........##########..................................................................."
Data "...................##########..........##########..................................................................."
Data "...................##########..........##########...PPP...PPP......................................................."
Data "...@...............##########..........##########...###...###...........^......^^....................^....G........."
Data "###############PP#################PP#############...###...###...############PP##########PP.....#####################"
Data "#################################################...###...###...##########################.....#####################"
Data "Plank Walk",1
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "...................................................................................................................................................................................."
Data "..........................................................................................======.......^............................................................................"
Data ".................................======..........................................======............=========........................................................................"
Data "........................======............=====...................####.........................................=====...=====....................=====...=====......................."
Data "...@...........======.............................======...####...####...#####.................................................=====..............................G................."
Data "############...............................................####...####...#####.........................................................######...................####################"
Data "############...............................................####...####...#####.........................................................######...................####################"
Data "Diamond Skies",2
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data "........................................................................................................................................................."
Data ".............................................................................................................*..........................................."
Data ".............................................................*.....................................................####.................................."
Data "......................................*...........................................................^................####.................................."
Data "...@...........*..................######........########......................*.*............##########............####................G................."
Data "##################........##############........############........##############...........##############........####....##############################"
Data "##################LLLLLLLL##############LLLLLLLL############LLLLLLLL##############LLLLLLLLLLL##############LLLLLLLL####LLLL##############################"
Data "Clockwork",3
Data "................................................................................................................................................"
Data "................................................................................................................................................"
Data "................................................................................................................................................"
Data "................................................................................................................................................"
Data "................................................................................................................................................"
Data "................................................................................................................................................"
Data "...................................................................####........................................................................."
Data "...................................................................####........................................................................."
Data "...................................................................####........................................................................."
Data "...................................................................####........................................................................."
Data "...................................................................####.............................................B...B......................."
Data ".............................................B.....................####...........o.................................B...B......................."
Data ".............................................B.....................####.........##########..........................B...B......................."
Data "....................................S........B.....................####.........##########...................S......B...B......................."
Data ".............................................B........T..t......O..####.........################....................B...B......................."
Data "...@............TT.......ttTT................B.....#######################......################..tt..TT............B...B.....G................."
Data "################################################...#######################......################################################################"
Data "################################################...#######################......################################################################"
Data "Lava Springs",2
Data "....................................###................................................................"
Data "....................................vvv................................................................"
Data "......................................................................................................."
Data "......................................................................................................."
Data "......................................................................................................."
Data "......................................................................................................."
Data "......................................................................................................."
Data "......................................................................................................."
Data "...................................................................#####..............^......G........."
Data "...................................................................vvvvv.......########################"
Data "................................PPP............................................########################"
Data "................................###............................................########################"
Data "................................###............................................########################"
Data "................................###...........^^...............................########################"
Data "................................###....############PP..........................########################"
Data "...@.....^......................###....##############......######PP#######PP...########################"
Data "#############PP....PPP....PPP...###....##############......#################...########################"
Data "###############LLLL###LLLL###LLL###LLLL##############LLLLLL#################LLL########################"
Data "Jungle Crossing",4
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "...........................................V..........................................................................V........................................................"
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "..............................................................................................................................................................................."
Data "...@.......................................................................^^.............................^^.......................^..............^^...........G..............."
Data "############LLL######..CC..CC..#######...........##############LL######################...CC..CC..###############LLLLLLLLLL################LLL#################################"
Data "############LLL######..........#######...........##############LL######################...........###############LLLLLLLLLL################LLL#################################"
Data "Moon Bounce",3
Data "..............................................................................#................................................."
Data "..............................................................................#................................................."
Data "..............................................................................#................................................."
Data "..............................................................................#................................................."
Data "..............................................................................#................................................."
Data "..............................................................................#................................................."
Data "..................................................*.................S.........#................................................."
Data "..............................................................................#................................................."
Data "...........................PPP................................................B................................................."
Data "...........................###................................................B................................................."
Data "...........................###................................................B................................................."
Data "...........................###................................................B................................................."
Data "......................PPP..###................................................B................................................."
Data "......................###..###................................................B................................................."
Data "......................###..###............TT..................................B.......................................G........."
Data "...@..................###..###....#############PP..........#####PP######################PP.....PPP....PPP..#####################"
Data "###########PP....PPP..###..###....###############..........###############################.....###....###..#####################"
Data "#############....###..###..###....###############..........###############################.....###....###..#####################"
Data "Lift Off",1
Data "................##############################################################......................................................................"
Data "........................##......##......##......##......##......##......##.........................................................................."
Data "........................##......##......##......##......##......##......##.........................................................................."
Data "........................##......##......##......##......##......##......##.........................................................................."
Data "........................##......##......##......##......##......##......##.........................................................................."
Data "........................##......##......##......##......##......vv......##.........................................................................."
Data "........................##......##......##......vv......##..............##.........................................................................."
Data "........................##......vv......##..............##..............##.........................................................................."
Data "........................##..............##..............vv..............vv.........................................................................."
Data "........................vv..............vv.........................................................................................................."
Data "..............................................................................................................^....................................."
Data "...................................................................................................................................................."
Data ".....................................F..........................^^.................................................................................."
Data "................................................^^..............##.................................................^................................"
Data "................................^^..............##..............##.......................................^.........................................."
Data "...@..........J.................##..............##......^^......##......^^...............^...^....W..........................^....G................."
Data "####################^^^^^^^^^^^^##^^^^^^^^^^^^^^##^^^^^^##^^^^^^##^^^^^^##^^^^######################....................############################"
Data "####################################################################################################....................############################"
Data "Fuel Line",2
Data ".........................................####################################################################################......................................"
Data ".................................................##........##........##........##........##........##........##........##.........................................."
Data ".................................................##........##........##........##........##........##........##........##.........................................."
Data ".................................................##........##........##........##........##........##........##........##.........................................."
Data ".................................................##........##........##........##........##........##........##........##.........................................."
Data ".................................................##........##........##........##........##........##........##........##.........................................."
Data ".................................................##........vv........##........##........##........##........vv........##.........................................."
Data ".................................................##..................##........##........vv........##..................##.........................................."
Data ".................................................vv..................vv........##..................vv..................vv.........................................."
Data "......................................................F........................vv.......................F.........................................................."
Data "..................................................................................................................................................................."
Data "....................................................................................F.............................................................................."
Data "..................................................................................................................................................................."
Data "...........................................................LL................................................LL...................................................."
Data "......................................J....................LL............................LL..................LL...................^................................"
Data "...@............^.......*..........######........LL........LL........LL..................LL........LL........LL........LL....##########...^^.....G................."
Data "############################.......######LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL######################################"
Data "############################LLLLLLL######LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL######################################"
Data "Night Shift",3
Data "...................................................................................................................................."
Data "...................................................................................................................................."
Data "...................................................................................................................................."
Data "...................................................................................................................................."
Data ".........................................................................###........................................................"
Data ".........................................................................###........................................................"
Data ".........................................................................###........................................................"
Data ".........................................................................###........................................................"
Data ".........................................................................###........................................................"
Data ".........................................................................###........................................................"
Data ".....................................................S.......B...........###........................................................"
Data ".............................................................B...........###.....^....^............................................."
Data "...................................tt........................B...........#################.........................................."
Data "...........................T.....======......................B...........###vvvvvvvvvvvvvv.........................................."
Data "........................======...............................B...........###................................T.....G................."
Data "...@...........TT.tt........................*................B........O..###.o...............tT..t......############################"
Data "#####################.....................######################...#################################....############################"
Data "#####################.....................######################...#################################....############################"
Data "Feather Sprint",1
Data "................##################################............................####################............................"
Data "..............................................................................####################............................"
Data "..............................................................................####################............................"
Data "..............................................................................####################............................"
Data "..............................................................................####################............................"
Data "..............................................................................####################............................"
Data "................................W.............................................####################............................"
Data "............................................^.................................####################............................"
Data "................................^.............................................####################............................"
Data "........................^.....................................................vvvvvvvvvvvvvvvvvvvv............................"
Data ".............................................................................................................................."
Data ".............................................................................................................................."
Data "........................................^....................................................................................."
Data "............................^..................^...........................W.................................................."
Data "....................^.................................^.....*............#####........^.......^..............................."
Data "...@..........W...................................##############.........#####....^.......^...........^.....G................."
Data "################..................................##############.........#####....................############################"
Data "################..................................##############LLLLLLLLL#####....................############################"
Data "Gauntlet",0
Data "..........................................................................................##########################################################.............................................................."
Data "...............................................................................................##.....##.....##.....##.....##.....##.....##.....##................................................................"
Data "...............................................................................................##.....##.....##.....##.....##.....##.....##.....##................................................................"
Data "...............................................................................................##.....##.....##.....##.....##.....##.....##.....##................................................................"
Data "...............................................................................................##.....##.....##.....##.....##.....##.....##.....##................................................................"
Data "...............................................................................................##.....vv.....##.....##.....##.....##.....##.....##................................................................"
Data "...............................................................................................##............##.....vv.....##.....##.....##.....vv................................................................"
Data "...............................................................................................##............##............##.....vv.....##......................................................................."
Data "...............................................................................................vv............##............##............##......................................................................."
Data "...................................................................................B.........................##............vv............##.............................^........................................."
Data "..........................^..^..............................................S......B.........................vv..........................vv......................................^................................"
Data "........................#######....................................................B..................^^.........................................................................................................."
Data "........................vvvvvvv....................................................B..................##............^^..........................^^................................................................"
Data "..........................................===......................................B..................##..F.........##............^^............##.................^.............................................."
Data "...................................====...........................TT..t............B....J......^^.....##............##............##............##...........................^...................................."
Data "...@...........^..^^.............................*.^...........###########################.....##.....##.....^^.....##.....^^.....##.....^^.....##..........W..........................^^...^...G................."
Data "################################................#######........###############################^##^^^^^##^^^^^##^^^^^##^^^^^##^^^^^##^^^^^##^^^^^##^^##########......................##############################"
Data "################################................#######LLLLLLLL###############################################################################################......................##############################"
' Laid out on the beat of its song (see BEAT_TICKS): the hero's left edge is at
' x = 80.5 + 115.2 * beat. Every take-off is on a beat, bounces are a beat and
' a half apart, the first pad is where the kick drum comes in (DROP_BEAT) and
' the goal is where the verse starts (VERSE_BEAT).
Data "Mirror Ball",5
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "............................................................................................................................................................................................................................................................................................................................................................"
Data "..........................................................................................................................................................................................................................................................................................................................^^................................"
Data ".................................................................................................................................................................................................................========........................###############..............................................#####################........................."
Data ".................................................................................................................................................................................................................................................###############..............................................#####################........................."
Data ".......................................................................................................................................................................................................=========..............*.....................vvv......vvv..............................................#####################........................."
Data ".........................................................................................^.................................................................................................................................######.............................................................................#####################...........G............."
Data "......................................................................#########...###############.............................................................................................========.....................######.............................................................................#####################..#######################"
Data "...@....................^..................^.................##################...###############..........^...................................^^.................tt.TT....TT.tt....tt.TT..................................######....................^........^...............................................#####################..#######################"
Data "###############################################################################...###############..###############PPP...PPP...PPP...####################...##################################..............................######.........###########################PPP...PPP....PPP....PPP..############PPP######################..#######################"
Data "###############################################################################...###############..##################...###...###...####################...##################################..............................######.........##############################...###....###....###..#####################################..#######################"
' The same way, to the next verse (from beat 104 of the song): the song stops on
' beat 60 for four beats, and the goal is where it comes back.
Data "Two Left Feet",6
Data ".....................................................................................................................................................................................................#...#....#....................................................................................................."
Data ".....................................................................................................................................................................................................#...#....#....................................................................................................."
Data ".....................................................................................................................................................................................................#...#....#....................................................................................................."
Data ".....................................................................................................................................................................................................#...#....#....................................................................................................."
Data ".............................................................................................................................................##################......................................#...#....#....................................................................................................."
Data ".............................................................................................................................................##################......................................#...#....#....................................................................................................."
Data ".............................................................................................................................................vvvvvvvvvvvvvvvvvv......................................v...v....v....................................................................................................."
Data ".................................................................................................tt.tt.....t........................................................................................................................................................................................................"
Data "..............................................................................................################............................................................................................................................................................tt........................................"
Data "..............................................................................................################.................................^...^....^....^.....................................*....*....*..........................................................########...................................."
Data ".........................................................................................===.........................................#################################....t..............................................TT.............................................########...................................."
Data ".....................................................................................................................................#################################...======....T.............................############.......................................===............................................."
Data "....................................................................................====..........................................................................................=======........................############......................................................................................."
Data "...........................................................................................................................................................................................#######...............############............................=========.................................................."
Data "................................................................................===..................................^......^..............................................................#######...............############.......^......^......^................................................................."
Data "...@...........^........^.......TT.TT.....tt.tt.....t........T.......TTT.............................................#......#..............................................................#######...............############.......#......#......#......................................^....^...^....^^.G........."
Data "###############################################################################..................................PPP.#..PPP.#.PPP..........................................................#######...............############..PPP..#.PPP..#.PPP..#PPP............................##################################"
Data "###############################################################################..................................###.#..###.#.###..........................................................#######...............############..###..#.###..#.###..####............................##################################"
' And to the bridge (from beat 264): the drums stop on beat 60, and the first pad
' of the finale is where they come back.
Data "Last Dance",7
Data "......................................................................................#....#...#....................................................................B..................................................#....#....................................................................................................................................#....#...#.........................................#...#....#.........................................."
Data "......................................................................................#....#...#....................................................................B..................................................#....#....................................................................................................................................v....v...v.........................................#...#....#.........................................."
Data "......................................................................................v....v...v....................................................................B..................................................#....#.......................................................................................................................................................................................#...#....#.........................................."
Data "....................................................................................................................................................................B..................................................#....#.......................................................................................................................................................................................#...#....#.........................................."
Data "....................................................................................................................................................................B..................................................#....#.......................................................................................................................................................................................#...#....#.........................................."
Data "....................................................................................................................................................................B..................................................v....v.......................................................................................................................................................................................v...v....v.........................................."
Data "..........................................................................................................................##################........................B..................................................................................................................................................................................................................................................................................................."
Data "..........................................................................................................................##################........................B............................................................................................................................................................................tt.tt...W.............................................................................................................."
Data "......................................................................^.......W...........................................vvvvvvvvvvvvvvvvvv.............S..........B.................................................*....*.................................................................................................................##################.........................T..........................*...*....*..........................................."
Data "..........................................................#########################................#######..........................................................B........................................................................................................................................................................##################................################........................................................................."
Data "..........................................................#########################................#######....T.....................................................B....................................................................................................................................................................===...................................################....T...................................................................."
Data ".............................................................................................................======.........^....^....^...^....TT.TT................B.......................................t.....................................................................................................................................................................................======....t..........................................................."
Data "......................................................................................................................####################################################.......................###################............#######....T.................................................................................==========....................................................................======...................................^......^^.G........."
Data "......................................................................................................................####################################################.......................###################............#######..=======....t.............................................................................................................................................................................###########..#########################"
Data "...........................................^.......^......................................................................................................................................^........................................................======....T................................................^.....^.............................................................................................................###########..#########################"
Data "...@...........^........T......^...........#.......#......................................................................................................................................#.................................................................======..........^......^.....tt.ttt....TT.TT......#.....#.............................................................................................................###########..#########################"
Data "####################################...PPP.#..PPP..#PPP....................................................................................................................########...PPP.#.PPP......................................................................#####################################PPP.#PPP..#.PPP.........................................................................................................###########..#########################"
Data "####################################...###.#..###..####....................................................................................................................########...###.#.###......................................................................########################################.####..#.###.........................................................................................................###########..#########################"

'=============================================================================
' GAME FLOW
'=============================================================================

Sub updateGame (held As Long)
    Static prevHeld As Long
    Dim fresh As Long, prevX As Single, prevY As Single
    fresh = held And Not prevHeld
    prevHeld = held
    stateTicks = stateTicks + 1
    frameCount = frameCount + 1
    discoTicks = discoTicks + 1
    If freeMove Then updateFloats

    Select Case gameState
        Case ST_TITLE
            ' attract mode: scroll the camera along the level
            camX = camX + 1.5
            If camX > levelCols * TILE - SW Then camX = 0
            If fresh Then
                levelDeaths = 0
                resetAttempt
                gameState = ST_PLAY
            End If

        Case ST_PLAY
            If teleT > 0 Then
                ' the world waits while the teleport plays out; simTick
                ' doesn't advance, so the level checker's results still hold
                updateTeleport
            Else
                prevX = hero.x: prevY = hero.y
                simTick = simTick + 1
                simEvents = 0
                simStep hero, held
                handleEvents
                If freeMove And hero.alive And Not hero.won Then
                    collectStars
                    timeLeft = timeLeft - 1
                    If timeLeft <= 5 * 60 And timeLeft > 0 And timeLeft Mod 60 = 0 Then sfx SFX_SWITCH
                    If timeLeft <= 0 Then timeLeft = 0: hero.alive = FALSE: hero.cause = DIE_TIME
                End If
                If simEvents And EV_TELEPORT Then
                    If freeMove Then
                        startTeleport prevX + hero.xv, prevY
                    Else
                        ' at most half a step off: beam out right in the middle
                        startTeleport Int((prevX + RUN_SPEED + HERO_W / 2) / TILE) * TILE + (TILE - HERO_W) / 2, prevY
                    End If
                End If
                If popLife > 0 Then popLife = popLife - 1
                If Not hero.alive Then
                    deathsTotal = deathsTotal + 1
                    levelDeaths = levelDeaths + 1
                    lastPct = progressPct
                    If lastPct > bestPct(levelNum) Then bestPct(levelNum) = lastPct
                    recordProgress levelNum
                    deathX = hero.x + HERO_W / 2: deathPending = TRUE
                    deathCause = hero.cause
                    burst hero.x + HERO_W / 2, hero.y + HERO_H / 2, 40, _RGB32(255, 255, 255)
                    burst hero.x + HERO_W / 2, hero.y + HERO_H / 2, 20, _RGB32(230, 70, 70)
                    shake = 10
                    sfx SFX_DIE
                    gameState = ST_DEAD
                    stateTicks = 0
                ElseIf hero.won Then
                    bestPct(levelNum) = 100
                    newBest = FALSE
                    If freeMove Then
                        timeBonus = timeLeft \ 6 ' a point per tenth of a second
                        allBonus = 0
                        If starsGot = nStars And nStars > 0 Then allBonus = ALL_STARS_BONUS
                        score = score + timeBonus + allBonus
                        If score > bestScore(levelNum) Then bestScore(levelNum) = score: newBest = TRUE
                    End If
                    recordProgress levelNum
                    burst goalX, hero.y, 60, _RGB32(255, 230, 90)
                    If victorySong <= 0 Then sfx SFX_WIN ' the song replaces it
                    gameState = ST_WON
                    stateTicks = 0
                End If
                If teleT = 0 Then followCamera
            End If

        Case ST_DEAD
            ' a short pause so a held button doesn't skip the result
            If fresh And stateTicks > 15 Then resetAttempt: gameState = ST_PLAY

        Case ST_WON
            If fresh And stateTicks > 40 Then
                If levelNum < levelCount Then
                    titleLevel = levelNum + 1
                    loadLevel titleLevel
                    levelDeaths = 0
                    resetAttempt
                    gameState = ST_PLAY
                Else
                    gameState = ST_END
                    stateTicks = 0
                End If
            End If

        Case ST_END
            If fresh And stateTicks > 40 Then
                titleLevel = 1
                loadLevel 1
                gameState = ST_TITLE
            End If
    End Select

    updateParticles
    updateClouds
    shake = shake * .85
    If shake < .3 Then shake = 0
    If squash > .08 Then
        squash = squash - .08
    ElseIf squash < -.08 Then
        squash = squash + .08
    Else
        squash = 0
    End If
End Sub

Sub resetAttempt
    attempt = attempt + 1
    ' the attempt that just ended becomes the dotted line
    If deathPending Then markX = deathX: markPct = lastPct: deathPending = FALSE
    recordProgress levelNum ' playing a level unlocks it on the title screen
    initHero hero
    simTick = 0
    discoTicks = 0
    tuneRestart = (levelTheme >= DISCO)
    resetStars
    squash = 0
    teleT = 0
    popLife = 0
    camX = cameraTarget
    stateTicks = 0
    gameState = ST_PLAY
End Sub

' Title screen: step to the next level you've already played, or can play next.
Sub pickLevel (dirn As Long)
    Dim n As Long
    n = titleLevel + dirn
    Do While n >= 1 And n <= levelCount
        If levelUnlocked(n) Then titleLevel = n: loadLevel n: Exit Sub
        n = n + dirn
    Loop
End Sub

Function playedCount&
    Dim n As Long, k As Long
    For n = 1 To levelCount
        If n = 1 Or progIndex(levelNames(n)) > 0 Then k = k + 1
    Next
    playedCount& = k
End Function

' Beating a level unlocks the next, even one added since you beat it.
Function levelUnlocked& (n As Long)
    levelUnlocked& = (n = 1) Or (progIndex(levelNames(n)) > 0)
    If n > 1 Then
        If bestPct(n - 1) = 100 Then levelUnlocked& = TRUE
    End If
End Function

Function progIndex& (nm As String)
    Dim i As Long
    For i = 1 To progCount
        If progName(i) = nm Then progIndex& = i: Exit Function
    Next
End Function

' The progress log is a text file next to the game: one "name|best%" line
' per level played, plus "|score" once it has a free-move best score. Levels are matched by name, so adding or reordering
' levels keeps what you've earned. (In QBJS the file only lasts the session.)
'--- loading screen and intro

' One more loading step done: paint more of the big hero and show it.
Sub loadTick
    If Not loading Then Exit Sub
    loadDone = loadDone + 1
    showLoading loadDone / LOAD_STEPS
End Sub

' The loading screen: the big hero painted from the top down, as far as
' fraction f of the loading has got (but taking LOAD_MIN seconds at least,
' so a fast start still shows it), with the scan line where it's painting.
Sub showLoading (f As Single)
    Dim target As Long, cap As Single, w As Long, x As Long, y As Long, i As Long, hw As Single
    target = BIG_ROW0 + (BIG_ROW1 - BIG_ROW0) * f
    cap = (Timer(.001) - loadStart) / LOAD_MIN
    If cap < 0 Then cap = 1 ' midnight
    If target > BIG_ROW0 + (BIG_ROW1 - BIG_ROW0) * cap Then target = BIG_ROW0 + (BIG_ROW1 - BIG_ROW0) * cap
    If target > BIG_ROW1 Then target = BIG_ROW1
    If target > paintedRows Then
        rawWrites bigIdle, TRUE
        paintHero bigIdle, 8, 0, BIG_SC, paintedRows, target - 1
        rawWrites bigIdle, FALSE
        paintedRows = target
    End If

    _Dest 0
    Line (0, 0)-(SW - 1, SH - 1), _RGB32(30, 26, 46), BF
    w = _Width(bigIdle)
    x = SW / 2 - (14.5 + HERO_PAD) * BIG_SC: y = BIG_FEET - (28 + HERO_PAD) * BIG_SC
    ' a soft shadow to stand on
    For i = -4 To 4
        hw = 54 * Sqr(1 - (i / 5) ^ 2)
        Line (SW / 2 - hw, BIG_FEET + i)-(SW / 2 + hw, BIG_FEET + i), _RGBA32(0, 0, 0, 70), BF
    Next
    _PutImage (x, y)-(x + w - 1, y + paintedRows - 1), bigIdle, 0, (0, 0)-(w - 1, paintedRows - 1)
    If paintedRows < BIG_ROW1 Then
        Line (x + 24, y + paintedRows)-(x + w - 25, y + paintedRows), _RGBA32(255, 230, 120, 200)
        Line (x + 24, y + paintedRows + 1)-(x + w - 25, y + paintedRows + 2), _RGBA32(255, 230, 120, 60), BF
    End If
    ' progress bar
    Line (SW / 2 - 90, 340)-(SW / 2 + 90, 343), _RGBA32(255, 255, 255, 40), BF
    Line (SW / 2 - 90, 340)-(SW / 2 - 90 + 180 * minf(f, (paintedRows - BIG_ROW0) / (BIG_ROW1 - BIG_ROW0)), 343), _RGB32(255, 230, 120), BF
    centerText "loading", 360, _RGBA32(255, 255, 255, 150)
    _Display
    _Limit 240 ' (and lets the browser draw, in QBJS)
End Sub

' After loading: the hero crouches and leaps off the top of the screen,
' leaving its shadow behind; then the dark opens up from where it jumped,
' a growing circle that shows the title screen's world, and the title
' drops in. Any key or click skips it.
Sub playIntro
    Dim t0 As Double, t As Single, k As Long, w As Long, h As Long, img As Long
    Dim sx As Single, sy As Single, lift As Single, u As Single, p As Single
    Dim feet As Single, ty As Single, x As Single, i As Long, alive As Long
    Dim jumped As Long, landed As Long, r As Single, dy As Single, y As Long
    t0 = Timer(.001)
    Do
        t = Timer(.001) - t0
        If t < 0 Then t = t + 86400
        If t > INTRO_LEN Then Exit Do
        While _MouseInput: Wend
        k = _KeyHit
        If k > 0 Or _MouseButton(1) Or _KeyDown(32) Then Exit Do

        ' crouch from 0.25 s, leap at 0.5 s (fast at first, so it's gone by 0.9 s)
        img = bigIdle: sx = 1: sy = 1: lift = 0
        If t < .5 Then
            p = (t - .25) / .25
            If p > 0 Then sx = 1 + .16 * p * p: sy = 1 - .18 * p * p
        Else
            If Not jumped Then sfx SFX_JUMP: jumped = TRUE
            u = t - .5
            img = bigRise
            lift = 400 * u + 1300 * u * u
            p = u / .15
            If p > 1 Then p = 1
            sx = .86 + .14 * p: sy = 1.16 - .16 * p
        End If
        feet = BIG_FEET - lift

        ' the world (no hero, no title text), seen through a hole in the dark
        ' that opens from the take-off spot once the hero has gone
        r = 0
        If t > .8 Then
            p = (t - .8) / .45
            If p > 1 Then p = 1
            r = 520 * p * p
            alive = hero.alive: hero.alive = FALSE
            gameState = -1
            render
            gameState = ST_TITLE: hero.alive = alive
        End If
        If t > 1 Then
            p = (t - 1) / .55
            If p > 1 Then p = 1
            dimScreen 90 * p
            ' the title falls, lands with a thud, and settles with a bounce
            If p < .6 Then
                ty = -60 + 170 * (p / .6) ^ 2
            Else
                If Not landed Then sfx SFX_ARRIVE: shake = 7: landed = TRUE
                ty = 110 - 16 * Sin((p - .6) / .4 * 3.1416)
            End If
            bigText "LEAP LINE", SW / 2, ty, 6, _RGB32(255, 255, 255)
            shake = shake * .88
        End If
        If r <= 0 Then
            Line (0, 0)-(SW - 1, SH - 1), _RGB32(30, 26, 46), BF
        ElseIf r < 520 Then
            For y = 0 To SH - 1
                dy = y - BIG_FEET
                If Abs(dy) >= r Then
                    Line (0, y)-(SW - 1, y), _RGB32(30, 26, 46)
                Else
                    x = Sqr(r * r - dy * dy)
                    Line (0, y)-(SW / 2 - x, y), _RGB32(30, 26, 46)
                    Line (SW / 2 + x, y)-(SW - 1, y), _RGB32(30, 26, 46)
                End If
            Next
            Circle (SW / 2, BIG_FEET), r, _RGBA32(255, 230, 120, 160)
        End If
        ' the shadow stays on the floor, shrinking and fading as the hero rises
        If r <= 0 Then
            p = 1 - lift / 300
            If p < .15 Then p = .15
            For i = -4 To 4
                x = 54 * p * Sqr(1 - (i / 5) ^ 2)
                Line (SW / 2 - x, BIG_FEET + i)-(SW / 2 + x, BIG_FEET + i), _RGBA32(0, 0, 0, 70 * p), BF
            Next
        End If
        ' dust kicked up at the take-off
        If jumped And t < .85 Then
            ' two puffs, each a few blobs that billow out and up, then shrink
            p = (t - .5) / .35
            For i = 0 To 7
                k = 1 - 2 * (i Mod 2) ' left, right
                x = SW / 2 + k * (26 + (40 + 22 * (i \ 2)) * Sqr(p))
                u = BIG_FEET - 6 - (8 + 7 * (i \ 2)) * Sqr(p)
                dy = (5 + 2 * (i \ 2)) * (1 - p * .7) ' half the puff's size
                Line (x - dy, u - dy)-(x + dy, u + dy), _RGBA32(240, 236, 255, 150 * (1 - p)), BF
            Next
        End If
        ' the hero, scaled about its feet
        w = _Width(img): h = _Height(img)
        x = SW / 2 - (14.5 + HERO_PAD) * BIG_SC * sx
        u = feet - (28 + HERO_PAD) * BIG_SC * sy
        _PutImage (x, u)-(x + w * sx - 1, u + h * sy - 1), img
        _Display
        _Limit 60
    Loop
    shake = 0
    ' don't let the key or click that skipped it start a level
    Do
        While _MouseInput: Wend
        _Limit 60
    Loop While _MouseButton(1) Or _KeyDown(32)
    Do While _KeyHit: Loop
End Sub

' The progress log and the generated sounds (sfx/) live in the current
' folder, which QB64-PE sets to the program's own folder. A macOS .app
' bundle (see tools/release.sh) ships the sounds in Contents/Resources/sfx,
' so the game runs from there, but nothing may be written inside the bundle
' (that breaks its signature, and a downloaded app may run from a read-only
' copy), so its progress log goes to ~/Library/Application Support/Leap Line.
$If WEB Then
$Else
Sub useDataFolder
    Dim exe As String, p As Long, d As String
    exe = Command$(0)
    p = InStr(exe, ".app/Contents/MacOS/")
    If p = 0 Then Exit Sub
    d = Left$(exe, p + 13) + "Resources"
    If _DirExists(d + "/sfx") Then ChDir d
    d = Environ$("HOME") + "/Library/Application Support"
    If Not _DirExists(d) Then Exit Sub
    d = d + "/Leap Line"
    If Not _DirExists(d) Then MkDir d
    progressFile = d + "/leapline.log"
End Sub
$End If

Sub loadProgress
    Dim i As Long, ff As Long, ln As String, p As Long, n As Long, nm As String, p2 As Long
    ReDim levelNames(1 To levelCount) As String
    For n = 1 To levelCount
        levelNames(n) = levelNameOf(n)
    Next
    progCount = 0
    If Not _FileExists(progressFile) Then Exit Sub
    ff = FreeFile
    Open progressFile For Input As #ff
    Do While Not EOF(ff)
        Line Input #ff, ln
        p = InStr(ln, "|")
        If p > 1 And progCount < 99 Then
            progCount = progCount + 1
            progName(progCount) = Left$(ln, p - 1)
            progBest(progCount) = Val(Mid$(ln, p + 1))
            p2 = InStr(p + 1, ln, "|")
            If p2 > 0 Then progScore(progCount) = Val(Mid$(ln, p2 + 1)) Else progScore(progCount) = 0
        End If
    Loop
    Close #ff
    For n = 1 To levelCount
        i = progIndex(levelNames(n))
        If i > 0 Then bestPct(n) = progBest(i): bestScore(n) = progScore(i)
    Next
End Sub

Sub recordProgress (n As Long)
    Dim i As Long, ff As Long, ln As String
    If headless Then Exit Sub
    i = progIndex(levelNames(n))
    If i = 0 Then
        If progCount >= 99 Then Exit Sub
        progCount = progCount + 1: i = progCount
        progName(i) = levelNames(n): progBest(i) = -1: progScore(i) = 0
    End If
    If progBest(i) = bestPct(n) And progScore(i) = bestScore(n) Then Exit Sub ' nothing new to save
    progBest(i) = bestPct(n): progScore(i) = bestScore(n)
    ff = FreeFile
    Open progressFile For Output As #ff
    For i = 1 To progCount
        ln = progName(i) + "|" + LTrim$(Str$(progBest(i)))
        If progScore(i) > 0 Then ln = ln + "|" + LTrim$(Str$(progScore(i)))
        Print #ff, ln
    Next
    Close #ff
End Sub

' "-beaten N" on the command line marks levels 1 to N as beaten in the
' progress log and unlocks level N + 1, as if they had been played through.
' Other entries in the log are kept.
Sub seedProgress (cmd As String)
    Dim p As Long, k As Long, n As Long, a As String
    p = InStr(LCase$(cmd), "-beaten")
    If p = 0 Then Exit Sub
    a = LTrim$(Mid$(cmd, p + 7)) ' "-beaten 5", "--beaten=5"
    If Left$(a, 1) = "=" Then a = Mid$(a, 2)
    k = Val(a)
    If k > levelCount Then k = levelCount
    For n = 1 To k
        bestPct(n) = 100
        recordProgress n
    Next
    If k >= 1 And k < levelCount Then recordProgress k + 1
End Sub

Function levelNameOf$ (n As Long)
    Dim i As Long, r As Long, s As String
    Restore
    Read i
    For i = 1 To n - 1
        Read s, r
        For r = 0 To ROWS - 1: Read s: Next
    Next
    Read s
    levelNameOf$ = s
End Function

Function progressPct&
    Dim p As Single
    p = (hero.x - startX) / (goalX - startX) * 100
    If p < 0 Then p = 0
    If p > 100 Then p = 100
    progressPct& = Int(p)
End Function

Sub followCamera
    If freeMove And gameState = ST_PLAY And stateTicks > 0 Then
        camX = camX + (cameraTarget - camX) * .1
    Else
        camX = cameraTarget
    End If
End Sub

Function cameraTarget!
    Dim t As Single
    If freeMove Then
        t = hero.x + HERO_W / 2 - SW / 2 + hero.facing * 90
    Else
        t = hero.x - SW * .28
    End If
    If t > levelCols * TILE - SW Then t = levelCols * TILE - SW
    If t < 0 Then t = 0
    cameraTarget! = t
End Function

Sub handleEvents
    Dim cx As Single, by As Single
    cx = hero.x + HERO_W / 2
    by = hero.y + HERO_H
    If simEvents And EV_JUMP Then squash = -.6: dust cx, by, 5: sfx SFX_JUMP
    If simEvents And EV_AIRJUMP Then squash = -.6: ring cx, by, _RGB32(120, 230, 255): sfx SFX_AIRJUMP
    If simEvents And EV_FLAP Then squash = -.3: sfx SFX_FLAP
    If hero.thrust And (frameCount Mod 2) = 0 Then
        spawnParticle cx - 6, by - 2, -.5 + (Rnd - .5) * .6, 1.5 + Rnd, 12, 2 + Rnd * 2, _RGBA32(255, 190, 90, 200)
    End If
    If simEvents And EV_LAND Then squash = .7: dust cx, by, 6
    If (simEvents And EV_BOUNCE) Or (simEvents And EV_BIGBOUNCE) Then
        squash = -.6: dust cx, by, 8
        If simEvents And EV_BOUNCE Then padFrame = frameCount
        If simEvents And EV_BIGBOUNCE Then
            ring cx, by, _RGB32(255, 140, 200): sfx SFX_BIGBOUNCE
            padLearned = TRUE
        Else
            sfx SFX_BOUNCE
            If Not padLearned Then showPopup "BOUNCE!", "press as you hit a pad to go higher", _RGB32(255, 160, 210)
        End If
    End If
    If simEvents And EV_GRAB Then squash = .4: sfx SFX_VINE
    If simEvents And EV_LETGO Then squash = -.5: sfx SFX_JUMP
    If simEvents And EV_GEM Then
        ring cx, hero.y, _RGB32(120, 230, 255): sfx SFX_GEM
        showPopup "+1 AIR JUMP", "press again in mid-air", _RGB32(120, 230, 255)
    End If
    If simEvents And EV_FUEL Then
        ring cx, hero.y, _RGB32(255, 150, 60): sfx SFX_GEM
        If hero.mode = MODE_JET Then
            showPopup "+FUEL", "", _RGB32(255, 160, 80)
        Else
            showPopup "FUEL", "useless without a jetpack", _RGB32(255, 160, 80)
        End If
    End If
    If simEvents And EV_EMPTY Then
        sfx SFX_FLAP: dust cx, hero.y + HERO_H / 2, 8
        showPopup "OUT OF FUEL", "", _RGB32(255, 120, 90)
    End If
    If simEvents And EV_DROP Then
        sfx SFX_FLAP: dust cx, hero.y + HERO_H, 8
        showPopup "JETPACK DROPPED", "it only lasts one flight", _RGB32(255, 160, 80)
    End If
    If simEvents And EV_WINGSOFF Then
        sfx SFX_FLAP: dust cx, hero.y + HERO_H / 2, 8
        showPopup "WINGS GONE", "", _RGB32(200, 230, 210)
    End If
    If simEvents And EV_SWITCH Then
        shake = 4: sfx SFX_SWITCH
        showPopup "SWITCH!", "barriers down", _RGB32(255, 210, 60)
    End If
    If simEvents And EV_MODE Then
        sfx SFX_MODE
        Select Case hero.mode
            Case MODE_JET
                ring cx, hero.y + HERO_H / 2, _RGB32(255, 150, 60)
                showPopup "JETPACK", "hold to fly, tap to nudge - one flight", _RGB32(255, 160, 80)
            Case MODE_WINGS
                ring cx, hero.y + HERO_H / 2, _RGB32(130, 240, 150)
                showPopup "WINGS", "jump as often as you like, briefly", _RGB32(140, 245, 160)
            Case Else
                ring cx, hero.y + HERO_H / 2, _RGB32(170, 210, 255)
                showPopup "ON FOOT", "normal jumps again", _RGB32(180, 215, 255)
        End Select
    End If
End Sub

Sub showPopup (t As String, hint As String, c As _Unsigned Long)
    popText = t: popHint = hint: popColor = c
    popLife = POP_TICKS
End Sub

' The simulation has already moved the hero; this only stages it on screen.
Sub startTeleport (fromX As Single, fromY As Single)
    teleT = TELE_TICKS
    teleFromX = fromX: teleFromY = fromY
    teleCamFrom = camX
    teleCamTo = cameraTarget
    ring fromX + HERO_W / 2, fromY + HERO_H / 2, _RGB32(220, 120, 255)
    sfx SFX_TELEPORT
End Sub

Sub updateTeleport
    Dim p As Single, q As Single
    teleT = teleT - 1
    p = teleProgress
    ' camera glides between the beam-out and beam-in, easing in and out
    q = (p - .3) / .45
    If q < 0 Then q = 0
    If q > 1 Then q = 1
    camX = teleCamFrom + (teleCamTo - teleCamFrom) * q * q * (3 - 2 * q)
    If p < .3 Then sparkle teleFromX + HERO_W / 2, teleFromY + HERO_H / 2
    If p > .75 Then sparkle hero.x + HERO_W / 2, hero.y + HERO_H / 2
    If teleT = Int(TELE_TICKS * .25) Then
        ring hero.x + HERO_W / 2, hero.y + HERO_H / 2, _RGB32(220, 120, 255)
        sfx SFX_ARRIVE
    End If
    If teleT = 0 Then followCamera
End Sub

Function teleProgress!
    teleProgress! = 1 - teleT / TELE_TICKS
End Function

'=============================================================================
' SIMULATION
' Everything that decides life or death lives in initHero/simStep and reads
' only `tiles()` and the HeroState passed in, so the solver can run it too.
'=============================================================================

Sub initHero (h As HeroState)
    h.x = startX
    h.y = startY
    h.yv = 0
    h.airJumps = 0
    h.mode = MODE_RUN
    h.grounded = TRUE
    h.coyote = 0
    h.buffer = 0
    h.heldPrev = TRUE ' the press that started this attempt must not also jump
    h.jumping = FALSE
    h.openMask = 0
    h.gemMask = 0
    h.alive = TRUE
    h.won = FALSE
    h.cause = DIE_NONE
    h.fuel = 0
    h.wingTicks = 0
    h.powerUsed = FALSE
    h.thrust = FALSE
    h.xv = 0
    h.facing = 1
    h.vine = 0
    h.vineCool = 0
    h.vineT = 0
    h.relVine = 0
    h.relOff = 0
    h.relSpd = 0
    h.clock = 0
    h.back = 0
    h.padTicks = 0
End Sub

' One tick of the hero, plus the world clock. The world (crocs, toggles,
' vines other than the one held) only moves on as the hero gains new ground:
' running, one tick of world time per tick. Hanging on a vine for as long as
' you like, or swinging back and forth, doesn't use any of it up, so once
' you're past the furthest point you'd reached, everything is where it would
' be had you run straight there, and what's ahead is down to timed jumps.
' Without vines this is exactly one world tick per tick (= simTick).
Sub simStep (h As HeroState, held As Long)
    Dim x0 As Single, wasVine As Long, c0 As Single
    x0 = h.x: wasVine = h.vine: c0 = h.clock
    worldTick = Int(h.clock + .001) + 1
    simMove h, held
    If freeMove Or (wasVine = 0 And h.vine = 0 And h.back <= 0) Then
        h.clock = h.clock + 1
    Else
        h.back = h.back - (h.x - x0) / RUN_SPEED
        If h.back < 0 Then h.clock = h.clock - h.back: h.back = 0
    End If
    If h.relVine > 0 Then easeVine h, h.clock - c0
End Sub

' A vine you let go of was swinging at its own pace, out of step with the
' world. Snapping it back would jerk it away, so it keeps swinging and its
' speed eases off or picks up until it's back in step (a few seconds at most),
' then it follows the world clock like the rest. dw is how far the world
' clock moved this tick.
Sub easeVine (h As HeroState, dw As Single)
    Dim pull As Single
    pull = -h.relOff * .03
    If pull > .6 Then pull = .6
    If pull < -.6 Then pull = -.6
    h.relSpd = h.relSpd + (dw + pull - h.relSpd) * VINE_EASE
    h.relOff = h.relOff + h.relSpd - dw
    If Abs(h.relOff) < .5 And Abs(h.relSpd - dw) < .05 Then h.relVine = 0: h.relOff = 0
End Sub

Sub simMove (h As HeroState, held As Long)
    Dim pressed As Long, wasGrounded As Long, prevBottom As Single
    Dim i As Long, landY As Single, ceilY As Single, bounced As Long

    pressed = held And Not h.heldPrev
    h.heldPrev = held
    If pressed Then h.buffer = BUFFER_TICKS
    If h.vineCool > 0 Then h.vineCool = h.vineCool - 1

    ' --- hanging on a vine: carried by it until the button is pressed
    If h.vine > 0 Then
        If pressed Then
            letGoVine h
            pressed = FALSE ' this press was for letting go, not a jump
        Else
            h.vineT = h.vineT + 1
            hangOnVine h
            touchTiles h
            If h.x >= goalX Then h.won = TRUE
            Exit Sub
        End If
    End If

    ' --- wings wear off
    If h.mode = MODE_WINGS And h.powerUsed Then
        h.wingTicks = h.wingTicks - 1
        If h.wingTicks <= 0 Then h.mode = MODE_RUN: h.jumping = FALSE: simEvents = simEvents Or EV_WINGSOFF
    End If

    ' --- jump input
    h.thrust = FALSE
    If h.mode = MODE_JET Then
        ' hold to thrust upwards; fuel burns only while held, so a quick tap
        ' is a small nudge that costs little
        h.buffer = 0
        If pressed Then h.powerUsed = TRUE
        If held And h.powerUsed And h.fuel > 0 Then
            h.thrust = TRUE
            h.yv = h.yv - JET_THRUST
            If h.yv < -JET_MAX_UP Then h.yv = -JET_MAX_UP
            h.fuel = h.fuel - 1
            If pressed Then simEvents = simEvents Or EV_FLAP
            If h.fuel <= 0 Then h.mode = MODE_RUN: h.jumping = FALSE: simEvents = simEvents Or EV_EMPTY
        End If
    Else
        If pressed And h.padTicks > 0 Then
            ' a press just after a bounce boosts it
            h.yv = h.yv - (PAD_HOLD_V - PAD_V)
            h.padTicks = 0
            h.buffer = 0
            simEvents = simEvents Or EV_BIGBOUNCE
        ElseIf h.buffer > 0 And (h.grounded Or h.coyote > 0) Then
            h.yv = -JUMP_V
            h.buffer = 0
            h.coyote = 0
            h.grounded = FALSE
            h.jumping = TRUE
            simEvents = simEvents Or EV_JUMP
        ElseIf pressed And Not h.grounded And (h.airJumps > 0 Or h.mode = MODE_WINGS) Then
            If h.mode = MODE_WINGS Then h.powerUsed = TRUE Else h.airJumps = h.airJumps - 1
            h.yv = -AIR_JUMP_V
            h.buffer = 0
            h.jumping = TRUE
            simEvents = simEvents Or EV_AIRJUMP
        End If
        ' releasing early cuts the jump short: the tap length sets the height
        If Not held And h.jumping And h.yv < -CUT_V Then h.yv = -CUT_V
    End If
    If h.buffer > 0 Then h.buffer = h.buffer - 1
    If h.padTicks > 0 Then h.padTicks = h.padTicks - 1

    ' --- gravity (a jetpack not used yet is just carried)
    If h.mode = MODE_JET And h.powerUsed Then
        h.yv = h.yv + JET_GRAVITY
        If h.yv > JET_MAX_FALL Then h.yv = JET_MAX_FALL
    Else
        h.yv = h.yv + GRAVITY
        If h.yv > MAX_FALL Then h.yv = MAX_FALL
    End If

    ' --- horizontal: always running. Hitting a wall is fatal, but small
    ' ledges (STEP_TOL pixels) are climbed automatically.
    If freeMove Then
        freeMoveStep h
        If Not h.alive Then Exit Sub
    Else
        h.x = h.x + RUN_SPEED
    End If
    If Not freeMove And overlapsSolid(h, h.x, h.y) Then
        For i = 1 To STEP_TOL
            If Not overlapsSolid(h, h.x, h.y - i) Then Exit For
        Next
        If i > STEP_TOL Then
            h.alive = FALSE: h.cause = DIE_CRASH
            If touchingLava(h, h.x, h.y) Then h.cause = DIE_LAVA
            Exit Sub
        End If
        h.y = h.y - i
    End If

    ' --- vertical
    wasGrounded = h.grounded
    prevBottom = h.y + HERO_H
    h.y = h.y + h.yv
    h.grounded = FALSE
    If h.yv >= 0 Then
        landY = findFloor(h, prevBottom, h.y + HERO_H)
        If landY >= 0 Then
            h.y = landY - HERO_H
            h.yv = 0
            h.grounded = TRUE
            If Not wasGrounded Then
                simEvents = simEvents Or EV_LAND
                ' the jetpack is for one flight: touching down drops it
                If h.mode = MODE_JET And h.powerUsed Then h.mode = MODE_RUN: h.fuel = 0: simEvents = simEvents Or EV_DROP
            End If
            h.jumping = FALSE
            If touchingLava(h, h.x, h.y + 1) Then h.alive = FALSE: h.cause = DIE_LAVA: Exit Sub
            bounced = onPad(h)
            If bounced Then
                ' not a jump: letting go doesn't cut it short, and a press
                ' made just before touching down is used up by the bounce
                h.yv = -PAD_V
                simEvents = (simEvents And Not EV_LAND) Or EV_BOUNCE
                h.padTicks = PAD_LATE
                If held Then h.yv = -PAD_HOLD_V: h.padTicks = 0: simEvents = simEvents Or EV_BIGBOUNCE
                h.grounded = FALSE
                h.buffer = 0
            End If
        End If
    Else
        ceilY = findCeiling(h)
        If ceilY >= 0 Then h.y = ceilY: h.yv = 0: h.padTicks = 0
    End If

    If h.grounded Or bounced Then
        h.coyote = 0
    ElseIf wasGrounded And Not h.jumping Then
        h.coyote = COYOTE_TICKS ' just walked off a ledge
    ElseIf h.coyote > 0 Then
        h.coyote = h.coyote - 1
    End If

    If h.mode = MODE_JET And h.y < 0 Then h.y = 0: h.yv = 0

    If Not h.grounded Then catchVine h

    touchTiles h
    If Not h.alive Then Exit Sub

    If h.y > WATER_Y - HERO_H / 2 Then h.alive = FALSE: h.cause = DIE_WATER: Exit Sub
    If h.x >= goalX Then h.won = TRUE
End Sub

' Walking under player control: ease towards the wanted speed, climb small
' ledges, stop at walls (lava walls still burn).
Sub freeMoveStep (h As HeroState)
    Dim target As Single, nx As Single, i As Long, dirn As Long
    target = moveDir * RUN_SPEED
    If moveDir <> 0 Then h.facing = moveDir
    If h.grounded Then
        h.xv = h.xv + (target - h.xv) * .35
    Else
        h.xv = h.xv + (target - h.xv) * .15
    End If
    If Abs(h.xv) < .05 Then h.xv = 0: Exit Sub
    nx = h.x + h.xv
    If nx < 0 Then nx = 0: h.xv = 0
    If nx > levelCols * TILE - HERO_W Then nx = levelCols * TILE - HERO_W: h.xv = 0
    If Not overlapsSolid(h, nx, h.y) Then h.x = nx: Exit Sub
    For i = 1 To STEP_TOL
        If Not overlapsSolid(h, nx, h.y - i) Then h.x = nx: h.y = h.y - i: Exit Sub
    Next
    ' blocked: slide up to the wall
    If h.xv > 0 Then dirn = 1 Else dirn = -1
    If touchingLava(h, h.x + dirn, h.y) Then h.alive = FALSE: h.cause = DIE_LAVA: Exit Sub
    Do While Abs(nx - h.x) > .01
        If overlapsSolid(h, h.x + dirn * .5, h.y) Then Exit Do
        h.x = h.x + dirn * .5
        If dirn * (h.x - nx) > 0 Then h.x = nx
    Loop
    h.xv = 0
End Sub

' Vines all swing together, so where a vine's tip is depends only on the
' tick: angle = VINE_AMP * sin(2 pi tick / VINE_PERIOD). That's the world
' tick, except for the vine being held, which goes on from where it was
' caught at its own pace (hero.vineT).
Function vineAngle! (tick As Single)
    vineAngle! = VINE_AMP * Sin(6.2831853 * tick / VINE_PERIOD)
End Function

' (Two functions rather than a Sub with output parameters: QBJS passes
' numbers to subs by value.)
Function vineTipX! (v As Long, tick As Single)
    vineTipX! = vineAX(v) + VINE_LEN * Sin(vineAngle(tick))
End Function

Function vineTipY! (v As Long, tick As Single)
    vineTipY! = vineAY(v) + VINE_LEN * Cos(vineAngle(tick))
End Function

' The hero hangs from the tip by the hands.
Sub hangOnVine (h As HeroState)
    h.x = vineTipX(h.vine, h.vineT) - HERO_W / 2: h.y = vineTipY(h.vine, h.vineT) - 2
    h.grounded = FALSE: h.coyote = 0: h.jumping = FALSE: h.buffer = 0
    h.xv = 0
End Sub

' Where vine v is in its swing: the world tick tick0 (worldTick in the
' simulation, one less when drawing), except for a vine that's still easing
' back into step after being let go (see easeVine).
Function vinePhase! (h As HeroState, v As Long, tick0 As Long)
    If v = h.relVine Then
        vinePhase! = h.clock + h.relOff + (tick0 - Int(h.clock + .001))
    Else
        vinePhase! = tick0
    End If
End Function

' Let go: keep the vine's speed, plus a little hop. The vine swings on from
' where it is and eases back into step with the others.
Sub letGoVine (h As HeroState)
    Dim o As Single
    h.yv = vineTipY(h.vine, h.vineT) - vineTipY(h.vine, h.vineT - 1) - 5
    h.xv = vineTipX(h.vine, h.vineT) - vineTipX(h.vine, h.vineT - 1)
    ' how far ahead of the world clock it is, the short way round the swing
    o = h.vineT - (h.clock + 1)
    o = o - VINE_PERIOD * Int(o / VINE_PERIOD + .5)
    h.relVine = h.vine: h.relOff = o: h.relSpd = 1
    h.vine = 0
    h.vineCool = VINE_COOL
    h.buffer = 0
    simEvents = simEvents Or EV_LETGO
End Sub

' Catch a vine whose tip is at the hero's hands.
Sub catchVine (h As HeroState)
    Dim v As Long, tx As Single, ty As Single, k As Single
    If h.vineCool > 0 Or nVines = 0 Then Exit Sub
    For v = 1 To nVines
        ' a vine you let go of is out of reach until it's back in step: it
        ' swings along with you, and catching it again mid-air isn't the idea
        k = vinePhase(h, v, worldTick)
        tx = vineTipX(v, k): ty = vineTipY(v, k)
        If v <> h.relVine And Abs(h.x + HERO_W / 2 - tx) < 16 Then
            If h.y > ty - 18 And h.y < ty + 16 Then
                h.vine = v
                h.vineT = k
                hangOnVine h
                simEvents = simEvents Or EV_GRAB
                Exit Sub
            End If
        End If
    Next
End Sub

' Crocodile jaws: shut (safe to stand on) for most of the cycle, then open.
Function crocOpen& (tick As Long)
    crocOpen& = (tick Mod CROC_PERIOD) >= CROC_OPEN_AT
End Function

Function tileAt& (c As Long, r As Long)
    If c < 0 Or c >= levelCols Or r < 0 Or r >= ROWS Then
        tileAt& = T_EMPTY
    Else
        tileAt& = tiles(c, r)
    End If
End Function

Function isSolid& (h As HeroState, c As Long, r As Long)
    Dim t As Long
    t = tileAt(c, r)
    isSolid& = (t = T_GROUND) Or (t = T_LAVA) Or (t = T_CROC) Or (t = T_PAD)
    If t = T_BARRIER Then isSolid& = ((h.openMask And 2 ^ gemIndex(c, r)) = 0) ' tileAt said c, r is on the map
End Function

Function overlapsSolid& (h As HeroState, x As Single, y As Single)
    Dim c As Long, r As Long
    overlapsSolid& = FALSE
    For c = Int((x - clearance) / TILE) To Int((x + HERO_W + clearance - .01) / TILE)
        For r = Int((y - clearance) / TILE) To Int((y + HERO_H - .01) / TILE)
            If isSolid(h, c, r) Then overlapsSolid& = TRUE: Exit Function
        Next
    Next
End Function

Function touchingLava& (h As HeroState, x As Single, y As Single)
    Dim c As Long, r As Long
    touchingLava& = FALSE
    For c = Int(x / TILE) To Int((x + HERO_W - .01) / TILE)
        For r = Int(y / TILE) To Int((y + HERO_H - .01) / TILE)
            If tileAt(c, r) = T_LAVA Then touchingLava& = TRUE: Exit Function
        Next
    Next
End Function

' Top y of the first floor crossed while moving from prevBottom to newBottom,
' or -1. Planks only catch you from above.
Function findFloor! (h As HeroState, prevBottom As Single, newBottom As Single)
    Dim c As Long, r As Long, t As Long, top As Single
    findFloor! = -1
    For r = Int(prevBottom / TILE) To Int((newBottom - .01) / TILE)
        top = r * TILE
        If top >= prevBottom - .5 And top <= newBottom Then
            For c = Int(h.x / TILE) To Int((h.x + HERO_W - .01) / TILE)
                t = tileAt(c, r)
                If isSolid(h, c, r) Or t = T_PLANK Then findFloor! = top: Exit Function
            Next
        End If
    Next
End Function

' Is there a bounce pad right under the hero's feet? (Any overlap will do.)
Function onPad& (h As HeroState)
    Dim c As Long, r As Long
    onPad& = FALSE
    r = Int((h.y + HERO_H + .5) / TILE)
    For c = Int(h.x / TILE) To Int((h.x + HERO_W - .01) / TILE)
        If tileAt(c, r) = T_PAD Then
            onPad& = TRUE
            padC = c: padR = r
            Exit Function
        End If
    Next
End Function

' Bottom y of a solid tile the head is inside after moving up, or -1.
Function findCeiling! (h As HeroState)
    Dim c As Long, r As Long
    findCeiling! = -1
    r = Int((h.y - clearance) / TILE)
    For c = Int(h.x / TILE) To Int((h.x + HERO_W - .01) / TILE)
        If isSolid(h, c, r) Then findCeiling! = (r + 1) * TILE + clearance: Exit Function
    Next
End Function

' How long alternating spikes stay up: two beats at the disco.
Function toggleLen!
    If levelTheme >= DISCO Then toggleLen! = BEAT_TICKS * 2 Else toggleLen! = TOGGLE_TICKS
End Function

Function toggleUp& (t As Long)
    Dim phase As Long
    phase = Int(worldTick / toggleLen) Mod 2
    toggleUp& = (t = T_TOGGLEA And phase = 0) Or (t = T_TOGGLEB And phase = 1)
End Function

' Hazards and pickups the hero's box is touching.
Sub touchTiles (h As HeroState)
    Dim c As Long, r As Long, t As Long, bit As Long, m As Long
    Dim hx1 As Single, hy1 As Single, hx2 As Single, hy2 As Single
    Dim tx As Single, ty As Single

    ' hazards: a slightly smaller box, so near misses feel fair (grown by
    ' `clearance` when the level checker measures how much room there is)
    hx1 = h.x + 2 - clearance: hx2 = h.x + HERO_W - 2 + clearance
    hy1 = h.y + 2 - clearance: hy2 = h.y + HERO_H - 1 + clearance
    For c = Int(hx1 / TILE) To Int((hx2 - .01) / TILE)
        For r = Int(hy1 / TILE) To Int((hy2 + 10) / TILE) ' + 10: open jaws reach above the head
            t = tileAt(c, r)
            tx = c * TILE: ty = r * TILE
            Select Case t
                Case T_CROC
                    ' only the snout (the croc's left tile) bites; the head
                    ' behind it is a safe spot, as in Pitfall
                    If crocOpen(worldTick) And tileAt(c - 1, r) <> T_CROC Then
                        If boxHit(hx1, hy1, hx2, hy2, tx, ty - 10, tx + TILE - 3, ty + TILE) Then
                            h.alive = FALSE: h.cause = DIE_CROC: Exit Sub
                        End If
                    End If
                Case T_SPIKE, T_TOGGLEA, T_TOGGLEB
                    If t = T_SPIKE Or toggleUp(t) Then
                        If boxHit(hx1, hy1, hx2, hy2, tx + 6, ty + 11, tx + TILE - 6, ty + TILE) Then
                            h.alive = FALSE: h.cause = DIE_SPIKE: Exit Sub
                        End If
                    End If
                Case T_SPIKEDOWN
                    If boxHit(hx1, hy1, hx2, hy2, tx + 6, ty, tx + TILE - 6, ty + TILE - 11) Then
                        h.alive = FALSE: h.cause = DIE_SPIKE: Exit Sub
                    End If
                Case T_LAVA
                    If boxHit(hx1, hy1, hx2, hy2, tx, ty, tx + TILE, ty + TILE) Then
                        h.alive = FALSE: h.cause = DIE_LAVA: Exit Sub
                    End If
            End Select
        Next
    Next

    ' pickups and triggers: the hero's real box
    For c = Int(h.x / TILE) To Int((h.x + HERO_W - .01) / TILE)
        For r = Int(h.y / TILE) To Int((h.y + HERO_H - .01) / TILE)
            t = tileAt(c, r)
            Select Case t
                Case T_GEM, T_FUEL
                    bit = 2 ^ gemIndex(c, r)
                    If (h.gemMask And bit) = 0 Then
                        h.gemMask = h.gemMask Or bit
                        If t = T_GEM Then
                            h.airJumps = h.airJumps + 1
                            simEvents = simEvents Or EV_GEM
                        Else
                            ' a can refills a running jetpack; without one it's wasted
                            If h.mode = MODE_JET Then h.fuel = h.fuel + fuelCanAmt
                            simEvents = simEvents Or EV_FUEL
                        End If
                    End If
                Case T_SWITCH
                    bit = 2 ^ gemIndex(c, r)
                    If (h.openMask And bit) = 0 Then h.openMask = h.openMask Or bit: simEvents = simEvents Or EV_SWITCH
                Case T_TELEIN, T_TELEOUT
                    ' auto-run: reaching the middle of an entrance teleports.
                    ' Free move: they're doors, up enters, and exits lead back
                    If freeMove Then
                        m = doorPress
                    Else
                        ' as wide as one step, so a run through hits it once
                        m = FALSE
                        If t = T_TELEIN Then
                            tx = h.x + HERO_W / 2 - (c * TILE + TILE / 2)
                            m = (tx >= -RUN_SPEED / 2 And tx < RUN_SPEED / 2)
                        End If
                    End If
                    If m And teleCol(c, r) >= 0 Then
                        doorPress = FALSE
                        h.x = teleCol(c, r) * TILE + (TILE - HERO_W) / 2
                        h.y = teleRow(c, r) * TILE + TILE - HERO_H
                        simEvents = simEvents Or EV_TELEPORT
                        Exit Sub
                    End If
                Case T_JET, T_WINGS, T_NORMAL
                    ' one-time pickups, like diamonds: gone once collected
                    bit = 2 ^ gemIndex(c, r)
                    If (h.gemMask And bit) = 0 Then
                        h.gemMask = h.gemMask Or bit
                        m = MODE_RUN
                        If t = T_JET Then m = MODE_JET
                        If t = T_WINGS Then m = MODE_WINGS
                        ' Free move: you may need to walk or climb to where it's
                        ' useful, so nothing runs out, and landing doesn't drop
                        ' the jetpack, until the first press that uses it. A
                        ' second jetpack mid-flight doesn't interrupt the thrust.
                        If m <> MODE_JET Or h.mode <> MODE_JET Then h.powerUsed = Not freeMove
                        If m = MODE_JET And h.fuel < jetFuelFull Then h.fuel = jetFuelFull
                        If m = MODE_WINGS Then h.wingTicks = wingFull
                        h.mode = m
                        h.jumping = FALSE
                        simEvents = simEvents Or EV_MODE
                    End If
            End Select
        Next
    Next
End Sub

Function boxHit& (ax1 As Single, ay1 As Single, ax2 As Single, ay2 As Single, bx1 As Single, by1 As Single, bx2 As Single, by2 As Single)
    boxHit& = ax1 < bx2 And ax2 > bx1 And ay1 < by2 And ay2 > by1
End Function

'=============================================================================
' LEVEL LOADING
'=============================================================================

Sub countLevels
    Restore
    Read levelCount
End Sub

Sub loadLevel (n As Long)
    Dim i As Long, r As Long, c As Long, s As String, ch As String
    Dim rowsText(0 To ROWS - 1) As String, gems As Long

    Restore
    Read levelCount
    ' skip earlier levels: each is name, theme, then ROWS rows
    For i = 1 To n - 1
        Read s, r
        For r = 0 To ROWS - 1: Read s: Next
    Next
    Read levelName, levelTheme
    levelCols = 0
    For r = 0 To ROWS - 1
        Read rowsText(r)
        If Len(rowsText(r)) > levelCols Then levelCols = Len(rowsText(r))
    Next

    levelNum = n
    discoTicks = 0
    ReDim tiles(0 To levelCols - 1, 0 To ROWS - 1) As Long
    ReDim gemIndex(0 To levelCols - 1, 0 To ROWS - 1) As Long
    ReDim teleCol(0 To levelCols - 1, 0 To ROWS - 1) As Long
    ReDim teleRow(0 To levelCols - 1, 0 To ROWS - 1) As Long
    goalX = (levelCols - 10) * TILE
    startX = 2 * TILE: startY = 15 * TILE + TILE - HERO_H
    gems = 0
    nVines = 0
    markX = -1: deathPending = FALSE

    For r = 0 To ROWS - 1
        For c = 0 To levelCols - 1
            ch = Mid$(rowsText(r), c + 1, 1)
            Select Case ch
                Case "#": tiles(c, r) = T_GROUND
                Case "=": tiles(c, r) = T_PLANK
                Case "^": tiles(c, r) = T_SPIKE
                Case "v": tiles(c, r) = T_SPIKEDOWN
                Case "L": tiles(c, r) = T_LAVA
                Case "*", "F"
                    If ch = "*" Then tiles(c, r) = T_GEM Else tiles(c, r) = T_FUEL
                    gemIndex(c, r) = gems Mod MAX_GEMS
                    gems = gems + 1
                Case "T": tiles(c, r) = T_TOGGLEA
                Case "t": tiles(c, r) = T_TOGGLEB
                Case "C": tiles(c, r) = T_CROC
                Case "V"
                    tiles(c, r) = T_VINE
                    If nVines < MAX_VINES Then
                        nVines = nVines + 1
                        vineAX(nVines) = c * TILE + TILE / 2: vineAY(nVines) = r * TILE
                    End If
                Case "P": tiles(c, r) = T_PAD
                Case "S": tiles(c, r) = T_SWITCH
                Case "B": tiles(c, r) = T_BARRIER
                Case "O": tiles(c, r) = T_TELEIN
                Case "o": tiles(c, r) = T_TELEOUT
                Case "J", "W", "N"
                    If ch = "J" Then tiles(c, r) = T_JET
                    If ch = "W" Then tiles(c, r) = T_WINGS
                    If ch = "N" Then tiles(c, r) = T_NORMAL
                    gemIndex(c, r) = gems Mod MAX_GEMS
                    gems = gems + 1
                Case "G": tiles(c, r) = T_GOAL: goalX = c * TILE: goalRow = r
                Case "@": startX = c * TILE + (TILE - HERO_W) / 2: startY = r * TILE + TILE - HERO_H
                Case Else: tiles(c, r) = T_EMPTY
            End Select
        Next
    Next
    pairTeleporters
    groupSwitches
    placeStars
    resetStars

    initHero hero
    If Not headless Then
        th = themes(levelTheme)
        bakeBackground
        bakeLevel
        initClouds
        glyphsRead = FALSE
    End If
    camX = 0
    attempt = 0
End Sub

' Free-move stars, placed from the level's own shape so every level gets
' them without editing its data. Walking left to right, follow the floor the
' auto-runner would be on: of the surfaces in each column (ground or plank
' with room above), take the one nearest the current floor, as long as it's
' no more than 3 tiles up (about a jump). Stars float at body height along
' the floor, 3 mark the top of a jump over each gap 3 tiles or wider, and
' long gaps (flying) get a line through the open air, all kept at least
' STAR_GAP columns apart. Nothing goes on or next to spikes, tar, lava or crocs.
' The countdown is set here too: the time it takes the auto-runner, half as
' much again and ten seconds more, rounded up to 5 s.
Sub placeStars
    Dim c As Long, r As Long, pathRow As Long, best As Long, gapStart As Long
    Dim c0 As Long, c1 As Long, i As Long, n As Long, h As Long, rr As Long
    Dim t As Single, lastC As Long, m As Long, reach As Long, lastPad As Long
    nStars = 0
    lastPad = -100
    lastC = -100 ' column of the last star placed: keep them STAR_GAP apart
    c0 = Int(startX / TILE) + 3
    c1 = Int(goalX / TILE) - 1
    pathRow = Int((startY + HERO_H) / TILE) + 1 ' the floor under the start
    gapStart = -1
    For c = Int(startX / TILE) To c1
        best = -1
        reach = 3 ' tiles up; a bounce pad just before takes you higher
        For r = 1 To ROWS - 1
            If tileAt(c, r) = T_PAD Then lastPad = c
        Next
        If c - lastPad <= 8 Then reach = 7
        For r = 1 To ROWS - 1
            If floorCell(c, r) Then
                If r >= pathRow - reach Then
                    If best < 0 Then
                        best = r
                    ElseIf Abs(r - pathRow) < Abs(best - pathRow) Then
                        best = r
                    End If
                End If
            End If
        Next
        If best < 0 Then
            If gapStart < 0 Then gapStart = c
        Else
            If gapStart >= 0 Then
                ' arc over the gap from gapStart to c - 1, peaking 2 tiles up:
                ' 3 stars at the top of the jump
                n = c - gapStart
                m = (n - 1) \ 2 ' the gap's middle column
                If n >= 3 And n <= 9 And gapStart > c0 And gapStart + m - 1 - lastC >= STAR_GAP Then
                    rr = pathRow
                    If best < rr Then rr = best
                    For i = m - 1 To m + 1
                        t = (i + 1) / (n + 1)
                        h = Int(4 * t * (1 - t) * 2 + .5)
                        addStar gapStart + i, rr - 1 - h
                    Next
                    lastC = gapStart + m + 1
                ElseIf n > 9 Then
                    ' too far to jump: a flying stretch. Stars STAR_GAP
                    ' apart, in the middle of the tallest open space there.
                    For i = 2 To n - 3
                        If gapStart + i - lastC >= STAR_GAP Then
                            r = openMiddle(gapStart + i)
                            If r > 0 Then addStar gapStart + i, r: lastC = gapStart + i
                        End If
                    Next
                End If
                gapStart = -1
            End If
            pathRow = best
            If c >= c0 And c - lastC >= STAR_GAP + 1 Then
                n = nStars
                addStar c, best - 1
                If nStars > n Then lastC = c
            End If
        End If
    Next
    timeLimit = ((goalX - startX) / RUN_SPEED * 1.5 + 600)
    timeLimit = -Int(-timeLimit / 300) * 300
End Sub

' Middle row of the longest run of empty tiles in column c (0 = none).
Function openMiddle& (c As Long)
    Dim r As Long, rn As Long, bestRun As Long, bestEnd As Long
    For r = 1 To ROWS - 2
        If tileAt(c, r) = T_EMPTY Then
            rn = rn + 1
            If rn > bestRun Then bestRun = rn: bestEnd = r
        Else
            rn = 0
        End If
    Next
    If bestRun >= 3 Then openMiddle& = bestEnd - bestRun \ 2
End Function

' Ground or plank at (c, r) with open air above it to stand in.
Function floorCell& (c As Long, r As Long)
    Dim t As Long
    floorCell& = FALSE
    t = tileAt(c, r)
    If t <> T_GROUND And t <> T_PLANK Then Exit Function
    If tileAt(c, r - 1) <> T_EMPTY Then Exit Function
    floorCell& = TRUE
End Function

Function dangerTile& (c As Long, r As Long)
    Select Case tileAt(c, r)
        Case T_SPIKE, T_SPIKEDOWN, T_LAVA, T_TOGGLEA, T_TOGGLEB, T_CROC
            dangerTile& = TRUE
        Case Else
            dangerTile& = FALSE
    End Select
End Function

Sub addStar (c As Long, r As Long)
    Dim dc As Long, dr As Long
    If nStars >= MAX_STARS Or r < 1 Then Exit Sub
    If tileAt(c, r) <> T_EMPTY Then Exit Sub
    For dc = -1 To 1
        For dr = -1 To 1
            If dangerTile(c + dc, r + dr) Then Exit Sub
        Next
    Next
    nStars = nStars + 1
    starX(nStars) = c * TILE + TILE / 2
    starY(nStars) = r * TILE + TILE / 2
End Sub

' A new attempt: all stars back, score and clock reset.
Sub resetStars
    Dim i As Long
    For i = 1 To nStars: starTaken(i) = FALSE: Next
    For i = 1 To FLOATS: floatLife(i) = 0: Next
    starsGot = 0: score = 0: combo = 0: comboTicks = 0
    timeLeft = timeLimit
End Sub

' Once per tick in free move: pick up stars the hero touches. One grabbed
' within COMBO_TICKS of the last raises the combo (and the chime's pitch).
Sub collectStars
    Dim i As Long, hx As Single, hy As Single, pts As Long
    If comboTicks > 0 Then comboTicks = comboTicks - 1 Else combo = 0
    hx = hero.x + HERO_W / 2: hy = hero.y + HERO_H / 2
    For i = 1 To nStars
        If Not starTaken(i) Then
            If Abs(starX(i) - hx) < 15 And Abs(starY(i) - hy) < 18 Then
                starTaken(i) = TRUE
                starsGot = starsGot + 1
                If combo < COMBO_MAX Then combo = combo + 1
                comboTicks = COMBO_TICKS
                pts = STAR_PTS * combo
                score = score + pts
                ring starX(i), starY(i), _RGB32(255, 225, 110)
                sfx SFX_STAR + combo - 1
                If combo > 1 Then addFloat starX(i), starY(i) - 14, "+" + LTrim$(Str$(pts)) + " x" + LTrim$(Str$(combo)) Else addFloat starX(i), starY(i) - 14, "+" + LTrim$(Str$(pts))
            End If
        End If
    Next
End Sub

Sub addFloat (x As Single, y As Single, t As String)
    floatNext = floatNext Mod FLOATS + 1
    floatX(floatNext) = x: floatY(floatNext) = y
    floatT(floatNext) = t: floatLife(floatNext) = 45
End Sub

Sub updateFloats
    Dim i As Long
    For i = 1 To FLOATS
        If floatLife(i) > 0 Then floatLife(i) = floatLife(i) - 1: floatY(i) = floatY(i) - .6
    Next
End Sub

Sub drawFloats (cx As Long, oy As Long)
    Dim i As Long, a As Long
    For i = 1 To FLOATS
        If floatLife(i) > 0 Then
            a = 255
            If floatLife(i) < 15 Then a = 255 * floatLife(i) / 15
            textAt floatT(i), floatX(i) - cx - _PrintWidth(floatT(i)) / 2, floatY(i) + oy, _RGBA32(255, 235, 140, a)
        End If
    Next
End Sub

' Stars bob and spin (squashed sideways), each a little out of step.
Sub drawStars (cx As Long, oy As Long)
    Dim i As Long, x As Single, y As Single, sx As Single, p As Single
    For i = 1 To nStars
        If Not starTaken(i) Then
            x = starX(i) - cx
            If x > -20 And x < SW + 20 Then
                y = starY(i) + oy + Sin(frameCount / 10 + i) * 2
                sx = Cos(frameCount / 14 + i * .7)
                If sx < 0 Then sx = -sx
                If sx < .15 Then sx = .15
                p = .6 + Sin(frameCount / 9 + i) * .06
                putCentered glow(GLOW_YELLOW), x, y, p, p
                putCentered sprStar, x, y, sx, 1
            End If
        End If
    Next
End Sub

' Each switch opens the barriers after it, up to the next switch: number the
' switches left to right and give each barrier the number of the switch
' before it (kept in gemIndex, which switches and barriers don't otherwise use).
Sub groupSwitches
    Dim c As Long, r As Long, n As Long
    n = -1
    For c = 0 To levelCols - 1
        For r = 0 To ROWS - 1
            If tiles(c, r) = T_SWITCH Then n = n + 1: gemIndex(c, r) = n Mod MAX_GEMS
        Next
        For r = 0 To ROWS - 1
            If tiles(c, r) = T_BARRIER Then
                If n < 0 Then gemIndex(c, r) = MAX_GEMS Else gemIndex(c, r) = n Mod MAX_GEMS
            End If
        Next
    Next
End Sub

' Each teleporter leads to the nearest exit to its right. Exits link back to
' their teleporter, for free-move mode where portals work both ways.
Sub pairTeleporters
    Dim c As Long, r As Long, c2 As Long, r2 As Long, found As Long
    For c = 0 To levelCols - 1
        For r = 0 To ROWS - 1
            teleCol(c, r) = -1
            If tiles(c, r) = T_TELEIN Then
                found = FALSE
                For c2 = c + 1 To levelCols - 1
                    For r2 = 0 To ROWS - 1
                        If tiles(c2, r2) = T_TELEOUT Then teleCol(c, r) = c2: teleRow(c, r) = r2: found = TRUE: Exit For
                    Next
                    If found Then Exit For
                Next
            End If
        Next
    Next
    For c = 0 To levelCols - 1
        For r = 0 To ROWS - 1
            If tiles(c, r) = T_TELEIN Then
                If teleCol(c, r) >= 0 Then
                    c2 = teleCol(c, r): r2 = teleRow(c, r)
                    teleCol(c2, r2) = c: teleRow(c2, r2) = r
                End If
            End If
        Next
    Next
End Sub

'=============================================================================
' RENDERING
'=============================================================================

Sub initThemes
    ' 0 meadow
    themes(0).skyTop = _RGB32(78, 180, 228): themes(0).skyBottom = _RGB32(186, 230, 240)
    themes(0).hillFar = _RGB32(122, 184, 150): themes(0).hillNear = _RGB32(84, 150, 98)
    themes(0).ground = _RGB32(176, 116, 64): themes(0).groundDark = _RGB32(140, 88, 48)
    themes(0).grass = _RGB32(92, 176, 72): themes(0).water = _RGB32(36, 150, 200)
    ' 1 dusk
    themes(1).skyTop = _RGB32(58, 48, 112): themes(1).skyBottom = _RGB32(242, 146, 112)
    themes(1).hillFar = _RGB32(138, 88, 128): themes(1).hillNear = _RGB32(92, 60, 104)
    themes(1).ground = _RGB32(122, 92, 112): themes(1).groundDark = _RGB32(92, 66, 88)
    themes(1).grass = _RGB32(214, 128, 150): themes(1).water = _RGB32(64, 72, 150)
    ' 2 desert
    themes(2).skyTop = _RGB32(238, 176, 96): themes(2).skyBottom = _RGB32(252, 232, 176)
    themes(2).hillFar = _RGB32(226, 164, 104): themes(2).hillNear = _RGB32(196, 124, 82)
    themes(2).ground = _RGB32(206, 148, 82): themes(2).groundDark = _RGB32(170, 110, 62)
    themes(2).grass = _RGB32(236, 198, 120): themes(2).water = _RGB32(226, 82, 34)
    themes(2).hotSea = TRUE
    ' 3 night
    themes(3).skyTop = _RGB32(14, 18, 48): themes(3).skyBottom = _RGB32(52, 62, 116)
    themes(3).hillFar = _RGB32(40, 50, 92): themes(3).hillNear = _RGB32(28, 34, 66)
    themes(3).ground = _RGB32(72, 82, 104): themes(3).groundDark = _RGB32(52, 58, 78)
    themes(3).grass = _RGB32(110, 206, 224): themes(3).water = _RGB32(22, 42, 96)
    themes(3).stars = TRUE
    ' 4 jungle
    themes(4).skyTop = _RGB32(34, 82, 56): themes(4).skyBottom = _RGB32(150, 196, 120)
    themes(4).hillFar = _RGB32(56, 112, 66): themes(4).hillNear = _RGB32(34, 74, 44)
    themes(4).ground = _RGB32(118, 86, 50): themes(4).groundDark = _RGB32(88, 62, 36)
    themes(4).grass = _RGB32(74, 156, 54): themes(4).water = _RGB32(44, 96, 78)
    themes(4).jungle = TRUE
    ' 5 disco
    themes(5).skyTop = _RGB32(20, 8, 40): themes(5).skyBottom = _RGB32(84, 22, 92)
    themes(5).hillFar = _RGB32(92, 34, 96): themes(5).hillNear = _RGB32(22, 10, 38)
    themes(5).ground = _RGB32(50, 36, 78): themes(5).groundDark = _RGB32(30, 20, 52)
    themes(5).grass = _RGB32(250, 190, 255): themes(5).water = _RGB32(46, 14, 74)
    themes(5).disco = TRUE
    ' 6 disco, blue
    themes(6).skyTop = _RGB32(4, 14, 44): themes(6).skyBottom = _RGB32(16, 78, 116)
    themes(6).hillFar = _RGB32(28, 88, 120): themes(6).hillNear = _RGB32(6, 20, 42)
    themes(6).ground = _RGB32(28, 50, 86): themes(6).groundDark = _RGB32(16, 30, 58)
    themes(6).grass = _RGB32(180, 240, 255): themes(6).water = _RGB32(10, 38, 78)
    themes(6).disco = TRUE
    ' 7 disco, red and gold
    themes(7).skyTop = _RGB32(40, 6, 14): themes(7).skyBottom = _RGB32(136, 48, 26)
    themes(7).hillFar = _RGB32(130, 60, 36): themes(7).hillNear = _RGB32(40, 10, 16)
    themes(7).ground = _RGB32(84, 36, 42): themes(7).groundDark = _RGB32(54, 20, 28)
    themes(7).grass = _RGB32(255, 222, 150): themes(7).water = _RGB32(80, 18, 22)
    themes(7).disco = TRUE
End Sub

' Hero frames, drawn smooth like the other sprites. Poses 0-5 run, 6 jump,
' 7 fall, 8 idle; each in HERO_SQ squash steps (squash and stretch is baked
' into the shapes rather than done by scaling, so the edges stay clean).
' Frame = pose * HERO_SQ + step. The feet touch the bottom middle of the image.
Sub initHeroSprites
    Dim pose As Long, q As Long
    For pose = 0 To 8
        For q = 0 To HERO_SQ - 1
            heroImg(pose * HERO_SQ + q) = makeHeroFrame(pose, (q - HERO_SQ \ 2) * .2, 1)
            rawWrites heroImg(pose * HERO_SQ + q), FALSE
        Next
        loadTick
    Next
    sprPack = makePack
    rawWrites sprPack, FALSE
End Sub

' Ellipse distance (approximate away from the edge, which is all we need).
Function sdEllipse! (px As Single, py As Single, cx As Single, cy As Single, rx As Single, ry As Single)
    Dim u As Single, v As Single, m As Single
    u = (px - cx) / rx: v = (py - cy) / ry
    m = rx
    If ry < m Then m = ry
    sdEllipse! = (Sqr(u * u + v * v) - 1) * m
End Function

' Lighting for the hero's round shapes: 0 in shadow .. 1 fully lit (top left).
Function heroLight! (px As Single, py As Single, cx As Single, cy As Single, rx As Single, ry As Single)
    Dim nx As Single, ny As Single, t As Single, lam As Single
    nx = (px - cx) / rx: ny = (py - cy) / ry
    t = 1 - nx * nx - ny * ny
    If t < 0 Then t = 0
    lam = -.45 * nx - .55 * ny + .75 * Sqr(t)
    If lam < 0 Then lam = 0
    If lam > 1 Then lam = 1
    heroLight! = lam
End Function

' s > 0 squashes (wide, short), s < 0 stretches (tall, thin). The sprite is
' 28 x 28 times sc. sc > 1 draws a big, sharp hero (the loading screen and
' intro, the icon and cover), with a margin of HERO_PAD units all round so
' the tails and feet aren't cut.
Function makeHeroFrame& (pose As Long, s As Single, sc As Long)
    Dim img As Long
    img = heroCanvas(sc)
    paintHero img, pose, s, sc, 0, _Height(img) - 1
    _Dest 0
    makeHeroFrame& = img
End Function

' An empty image for makeHeroFrame / paintHero, ready to be painted into.
Function heroCanvas& (sc As Long)
    Dim pad As Long
    If sc > 1 Then pad = HERO_PAD
    heroCanvas& = newSprite((28 + pad * 2) * sc, (28 + pad * 2) * sc)
End Function

' Paints rows y0 to y1 of a hero frame into img (made by heroCanvas), so a
' big one can be drawn a band at a time, as the loading screen does.
Sub paintHero (img As Long, pose As Long, s As Single, sc As Long, y0 As Long, y1 As Long)
    Dim px As Long, py As Long, X As Single, Y As Single, d As Single, e As Single
    Dim ink As _Unsigned Long, red As _Unsigned Long, redDark As _Unsigned Long
    Dim bx As Single, by As Single, rx As Single, ry As Single, bob As Single, lt As Single
    Dim f1x As Single, f1y As Single, f2x As Single, f2y As Single, ph As Single
    Dim a1 As Single, a2 As Single, eyeDy As Single, bandY As Single, bandH As Single
    Dim kx As Single, ky As Single, e1x As Single, e2x As Single, ey As Single
    Dim GY As Single
    GY = 28
    ink = _RGB32(34, 32, 52)
    red = _RGB32(240, 82, 78): redDark = _RGB32(150, 34, 50)

    ' pose: feet, body bob, headband tail angles (pi = straight back), gaze
    If pose <= 5 Then
        ph = pose / 6 * 6.2832
        f1x = 14 + 3.4 * Cos(ph): f1y = GY - 1.9 - 2.2 * maxf(0, Sin(ph))
        f2x = 14 - 3.4 * Cos(ph): f2y = GY - 1.9 - 2.2 * maxf(0, -Sin(ph))
        bob = .9 * Abs(Sin(ph))
        a1 = 3.1416 + .12 + .2 * Sin(ph * 2): a2 = 3.1416 - .28 + .2 * Sin(ph * 2 + 1.3)
        eyeDy = 0
    ElseIf pose = 6 Then ' rising: feet tucked, tails pulled down, looking up
        f1x = 15.5: f1y = GY - 3.6: f2x = 11: f2y = GY - 2.6
        bob = 1: a1 = 3.1416 - .55: a2 = 3.1416 - .95: eyeDy = -1
    ElseIf pose = 7 Then ' falling: feet reaching down, tails up, looking down
        f1x = 17: f1y = GY - 2.2: f2x = 11.5: f2y = GY - 1.9
        bob = 0: a1 = 3.1416 + .6: a2 = 3.1416 + .25: eyeDy = .9
    Else ' idle
        f1x = 17: f1y = GY - 1.9: f2x = 11: f2y = GY - 1.9
        bob = 0: a1 = 3.1416 - .35: a2 = 3.1416 - .75: eyeDy = 0
    End If

    rx = 8 * (1 + s * .3): ry = 7.6 * (1 - s * .25)
    bx = 14.5: by = GY - 3 - ry - bob
    bandY = by - ry * .55: bandH = 1.9 * (ry / 7.6)
    kx = bx - rx + 1.2: ky = bandY + .3 ' headband knot at the back
    ey = by + .3 * (ry / 7.6) + eyeDy
    e1x = bx + rx * .2: e2x = bx + rx * .6

    Dim pad As Long
    If sc > 1 Then pad = HERO_PAD
    _Dest img
    covScale = sc
    For py = y0 To y1
        For px = 0 To _Width(img) - 1
            X = (px + .5) / sc - pad: Y = (py + .5) / sc - pad
            pxBegin
            ' headband tails, back one first
            d = sdFeather(X, Y, kx, ky, a2, 6, 1.5)
            pxLayer ink, cov(d - .5): pxLayer redDark, cov(d + .6)
            d = sdFeather(X, Y, kx, ky, a1, 7.5, 1.7)
            pxLayer ink, cov(d - .5): pxLayer mixColor(redDark, red, .55), cov(d + .6)
            ' feet, behind the body
            d = sdEllipse(X, Y, f2x, f2y, 2.9, 2)
            pxLayer ink, cov(d): pxLayer _RGB32(58, 56, 84), cov(d + 1)
            d = sdEllipse(X, Y, f1x, f1y, 2.9, 2)
            pxLayer ink, cov(d): pxLayer mixColor(_RGB32(58, 56, 84), _RGB32(104, 100, 140), (f1y - Y + 1) / 3), cov(d + 1)
            ' body
            d = sdEllipse(X, Y, bx, by, rx, ry)
            pxLayer ink, cov(d)
            lt = heroLight(X, Y, bx, by, rx, ry)
            pxLayer mixColor(_RGB32(172, 166, 206), _RGB32(255, 253, 246), .15 + lt * 1.1), cov(d + 1.1)
            ' headband, clipped to the body
            e = Abs(Y - bandY + (X - bx) * .06) - bandH
            If d + 1.1 > e Then e = d + 1.1
            pxLayer mixColor(redDark, red, .2 + lt * 1.1), cov(e)
            pxLayer _RGBA32(255, 220, 210, 150), cov(Abs(Y - (bandY - bandH * .45) + (X - bx) * .06) - .35) * cov(d + 1.6) * lt
            ' knot
            d = sdCircle(X, Y, kx, ky, 1.9)
            pxLayer ink, cov(d): pxLayer mixColor(redDark, red, .5), cov(d + .9)
            ' eyes: the far one narrower, each with a catchlight
            d = sdEllipse(X, Y, e1x, ey, 1.55, 2.6 * (ry / 7.6))
            pxLayer ink, cov(d)
            d = sdEllipse(X, Y, e2x, ey, 1.2, 2.45 * (ry / 7.6))
            pxLayer ink, cov(d)
            pxLayer _RGB32(255, 255, 255), cov(sdCircle(X, Y, e1x + .45, ey - 1.1, .5))
            pxLayer _RGB32(255, 255, 255), cov(sdCircle(X, Y, e2x + .35, ey - 1.1, .4))
            ' cheek
            pxLayer _RGBA32(255, 120, 140, 110), cov(sdEllipse(X, Y, bx + rx * .5, ey + 3.1, 1.6, 1.1))
            pxEnd px, py
        Next
    Next
    covScale = 1
End Sub

' The jetpack the hero wears: a canister with a nozzle, lit from the left.
Function makePack&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    Dim ink As _Unsigned Long
    ink = _RGB32(40, 40, 58)
    img = newSprite(9, 14)
    For py = 0 To 13
        For px = 0 To 8
            X = px + .5: Y = py + .5
            pxBegin
            d = sdBox(X, Y, 4.5, 6, 4, 5.5, 2.2)
            pxLayer ink, cov(d)
            pxLayer mixColor(_RGB32(220, 222, 236), _RGB32(120, 122, 146), (X - 1.5) / 6), cov(d + 1)
            pxLayer _RGB32(255, 138, 48), cov(Abs(Y - 5) - .9) * cov(d + 1.5)
            d = sdBox(X, Y, 4.5, 12.3, 2.3, 1.4, .5)
            pxLayer ink, cov(d): pxLayer _RGB32(96, 98, 120), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makePack& = img
End Function

Function minf! (a As Single, b As Single)
    If a < b Then minf! = a Else minf! = b
End Function

Function maxf! (a As Single, b As Single)
    If a > b Then maxf! = a Else maxf! = b
End Function

Function mixColor~& (a As _Unsigned Long, b As _Unsigned Long, tt As Single)
    Dim t As Single
    t = tt
    If t < 0 Then t = 0
    If t > 1 Then t = 1
    mixColor~& = _RGB32(_Red32(a) + (_Red32(b) - _Red32(a)) * t, _Green32(a) + (_Green32(b) - _Green32(a)) * t, _Blue32(a) + (_Blue32(b) - _Blue32(a)) * t)
End Function

Function shade~& (c As _Unsigned Long, f As Single)
    Dim r As Single, g As Single, b As Single
    r = _Red32(c) * f: g = _Green32(c) * f: b = _Blue32(c) * f
    If r > 255 Then r = 255
    If g > 255 Then g = 255
    If b > 255 Then b = 255
    shade~& = _RGB32(r, g, b)
End Function

' Cheap deterministic noise so baked textures look the same every time.
Function hash01! (a As Long, b As Long)
    Dim v As Long
    v = (a * 73 + b * 151 + a * b * 7) Mod 997
    hash01! = v / 997
End Function

' Triangle with its tip at (cx, peakY) and a flat base at baseY (either side).
Sub fillCircle (cx As Single, cy As Single, r As Single, c As _Unsigned Long)
    Dim y As Long, w As Single
    For y = Int(cy - r) To Int(cy + r)
        w = r * r - (y - cy) * (y - cy)
        If w > 0 Then w = Sqr(w): Line (cx - w, y)-(cx + w, y), c
    Next
End Sub

' Jungle backdrop: rows of tree trunks under a leafy canopy, in the same two
' wrapping parallax strips the hills use (drawn at x, x - 2 screens and
' x + 2 screens so the wrap is seamless).
Sub bakeJungle
    Dim i As Long, k As Long, x As Single, w As Single, img As Long, col As _Unsigned Long, dk As _Unsigned Long
    For k = 0 To 1
        img = _NewImage(SW * 2, SH, 32)
        _Dest img
        If k = 0 Then col = th.hillFar Else col = th.hillNear
        dk = shade(col, .75)
        For i = 0 To 11 + k * 4
            x = i * SW * 2 / (12 + k * 4) + hash01(i, 21 + k) * 60
            w = 10 + hash01(i, 23 + k) * 12 + k * 10
            jungleTrunk x, w, col, dk
            jungleTrunk x - SW * 2, w, col, dk
            jungleTrunk x + SW * 2, w, col, dk
        Next
        ' canopy along the top
        For i = 0 To 40
            x = i * SW * 2 / 40
            w = 30 + hash01(i, 31 + k) * 30 + k * 10
            fillCircle x, 10 + k * 20 + hash01(i, 33 + k) * 40, w, shade(col, 1.15 - k * .1)
            fillCircle x - SW * 2, 10 + k * 20 + hash01(i, 33 + k) * 40, w, shade(col, 1.15 - k * .1)
            fillCircle x + SW * 2, 10 + k * 20 + hash01(i, 33 + k) * 40, w, shade(col, 1.15 - k * .1)
        Next
        If k = 0 Then farImg = img Else nearImg = img
    Next
    _Dest 0
End Sub

Sub jungleTrunk (x As Single, w As Single, col As _Unsigned Long, dk As _Unsigned Long)
    Line (x, 0)-Step(w, SH), col, BF
    Line (x + w * .65, 0)-Step(w * .35, SH), dk, BF
    ' roots
    fillTri x + w / 2, SH - 30, w * .9, SH, col
End Sub

Sub fillTri (cx As Single, peakY As Single, halfW As Single, baseY As Single, c As _Unsigned Long)
    Dim y As Long, w As Single, y1 As Long, y2 As Long
    If baseY >= peakY Then y1 = Int(peakY): y2 = Int(baseY) Else y1 = Int(baseY): y2 = Int(peakY)
    For y = y1 To y2
        w = halfW * Abs(y - peakY) / (Abs(baseY - peakY) + .001)
        Line (cx - w, y)-(cx + w, y), c
    Next
End Sub

Sub bakeBackground
    Dim y As Long, i As Long, x As Single, h As Single, w As Single

    If skyImg <> 0 Then _FreeImage skyImg
    skyImg = _NewImage(SW, SH, 32)
    _Dest skyImg
    For y = 0 To SH - 1
        Line (0, y)-(SW - 1, y), mixColor(th.skyTop, th.skyBottom, y / SH)
    Next
    If th.stars Then
        For i = 1 To 90
            PSet (hash01(i, 3) * SW, hash01(i, 11) * SH * .6), _RGBA32(255, 255, 255, 80 + hash01(i, 5) * 170)
        Next
    End If

    If th.jungle Then
        If farImg <> 0 Then _FreeImage farImg
        If nearImg <> 0 Then _FreeImage nearImg
        bakeJungle
        Exit Sub
    End If
    If th.disco Then
        If farImg <> 0 Then _FreeImage farImg
        If nearImg <> 0 Then _FreeImage nearImg
        bakeDisco
        Exit Sub
    End If

    ' hill strips are 2 screens wide and wrap seamlessly
    If farImg <> 0 Then _FreeImage farImg
    farImg = _NewImage(SW * 2, SH, 32)
    _Dest farImg
    For i = 0 To 9
        x = i * SW * 2 / 10 + hash01(i, 1) * 80
        h = 140 + hash01(i, 2) * 120
        w = 160 + hash01(i, 4) * 120
        fillTri x, SH - h - 40, w, SH, th.hillFar
        fillTri x + SW * 2, SH - h - 40, w, SH, th.hillFar
        fillTri x - SW * 2, SH - h - 40, w, SH, th.hillFar
    Next
    If nearImg <> 0 Then _FreeImage nearImg
    nearImg = _NewImage(SW * 2, SH, 32)
    _Dest nearImg
    For i = 0 To 13
        x = i * SW * 2 / 14 + hash01(i, 7) * 60
        h = 80 + hash01(i, 8) * 90
        w = 110 + hash01(i, 9) * 90
        fillTri x, SH - h, w, SH, th.hillNear
        fillTri x + SW * 2, SH - h, w, SH, th.hillNear
        fillTri x - SW * 2, SH - h, w, SH, th.hillNear
    Next
    _Dest 0
End Sub

Sub initClouds
    Dim i As Long
    For i = 1 To 8
        clouds(i).x = Rnd * SW * 2
        clouds(i).y = 20 + Rnd * 160
        clouds(i).w = 60 + Rnd * 100
        clouds(i).speed = .1 + Rnd * .3
    Next
End Sub

' Static tiles are drawn once into a level-sized image.
Sub bakeLevel
    Dim c As Long, r As Long, t As Long, x As Long, y As Long, i As Long

    If levelImg <> 0 Then _FreeImage levelImg
    levelImg = _NewImage(levelCols * TILE, SH, 32)
    rawWrites levelImg, TRUE
    _Dest levelImg
    For c = 0 To levelCols - 1
        For r = 0 To ROWS - 1
            t = tiles(c, r)
            x = c * TILE: y = r * TILE
            Select Case t
                Case T_GROUND
                    Line (x, y)-Step(TILE - 1, TILE - 1), th.ground, BF
                    If th.disco Then Line (x + 3, y + 3)-Step(TILE - 7, TILE - 7), shade(th.ground, 1.2 - .35 * ((c + r) Mod 2)), BF
                    For i = 0 To 2
                        If th.disco Then Exit For ' panels, not dirt
                        Line (x + 3 + hash01(c, r * 3 + i) * 17, y + 4 + hash01(r, c * 5 + i) * 16)-Step(2, 2), th.groundDark, BF
                    Next
                    If tileAt(c - 1, r) <> T_GROUND Then Line (x, y)-Step(2, TILE - 1), shade(th.ground, 1.15), BF
                    If tileAt(c + 1, r) <> T_GROUND Then Line (x + TILE - 3, y)-Step(2, TILE - 1), th.groundDark, BF
                    If tileAt(c, r - 1) <> T_GROUND And tileAt(c, r - 1) <> T_PAD And th.disco Then
                        Line (x, y)-Step(TILE - 1, 1), th.grass, BF
                    ElseIf tileAt(c, r - 1) <> T_GROUND And tileAt(c, r - 1) <> T_PAD Then
                        Line (x, y)-Step(TILE - 1, 6), th.grass, BF
                        Line (x, y)-Step(TILE - 1, 1), shade(th.grass, 1.25), BF
                        Line (x, y + 7)-Step(TILE - 1, 1), shade(th.grass, .7), BF
                    End If
                Case T_PAD
                    ' the socket; the pad itself moves (see drawDynamicTiles)
                    Line (x, y + 10)-Step(TILE - 1, TILE - 11), th.ground, BF
                    Line (x, y + 6)-Step(TILE - 1, 10), shade(th.groundDark, .6), BF
                Case T_PLANK
                    If th.disco Then ' glass, lit by drawDanceFloor
                        Line (x, y)-Step(TILE - 1, 7), th.ground, BF
                        Line (x, y)-Step(TILE - 1, 1), th.grass, BF
                        _Continue
                    End If
                    Line (x, y)-Step(TILE - 1, 7), _RGB32(150, 98, 54), BF
                    Line (x, y)-Step(TILE - 1, 1), _RGB32(196, 140, 84), BF
                    Line (x, y + 6)-Step(TILE - 1, 1), _RGB32(96, 60, 34), BF
                    Line (x + TILE - 2, y)-Step(1, 7), _RGB32(96, 60, 34), BF
                Case T_SPIKE
                    _PutImage (x, y), sprSpikeUp
                Case T_SPIKEDOWN
                    _PutImage (x, y), sprSpikeDown
                Case T_LAVA
                    ' the top of a pool is left open here: drawLiquidTop
                    ' draws its moving surface every frame
                    i = 0
                    If liquidSurface(c, r) Then i = LIQUID_TOP
                    If th.jungle Then ' tar pit
                        Line (x, y + i)-Step(TILE - 1, TILE - 1 - i), _RGB32(34, 30, 36), BF
                        If i Then Line (x + 4 + hash01(c, r) * 12, y + 10)-Step(3, 2), _RGB32(70, 64, 76), BF
                    Else
                        Line (x, y + i)-Step(TILE - 1, TILE - 1 - i), _RGB32(214, 64, 30), BF
                        Line (x, y + 9 + hash01(c, r) * 4)-Step(TILE - 1, 3), _RGB32(255, 168, 48), BF
                    End If
            End Select
        Next
    Next
    rawWrites levelImg, FALSE
    _Dest 0
End Sub

Sub render
    Dim cx As Long, ox As Long, oy As Long, i As Long, p As Single, sx As Single, sy As Single

    ox = 0: oy = 0
    If shake > 0 Then ox = (Rnd - .5) * shake * 2: oy = (Rnd - .5) * shake * 2
    cx = Int(camX)

    _PutImage (0, 0), skyImg
    drawParallax farImg, cx * .2, 0
    drawClouds cx
    If th.disco Then drawDisco cx Else drawParallax nearImg, cx * .45, 0
    _PutImage (ox, oy)-(ox + SW - 1, oy + SH - 1), levelImg, 0, (cx, 0)-(cx + SW - 1, SH - 1)
    If th.disco Then drawDanceFloor cx - ox, oy
    drawVines cx - ox, oy
    drawDynamicTiles cx - ox, oy
    If freeMove Then drawStars cx - ox, oy
    If gameState = ST_PLAY Or gameState = ST_DEAD Then drawAttemptMark cx - ox, oy
    If gameState <> ST_TITLE And hero.alive Then
        If teleT > 0 Then
            p = teleProgress
            If p < .3 Then
                ' beam out where the hero stepped in
                sx = hero.x: sy = hero.y
                hero.x = teleFromX: hero.y = teleFromY
                drawBeam cx - ox, oy, p / .3
                drawHero cx - ox, oy, 1 - p / .3
                hero.x = sx: hero.y = sy
            ElseIf p > .75 Then
                drawBeam cx - ox, oy, 1 - (p - .75) / .25
                drawHero cx - ox, oy, (p - .75) / .25
            End If
        Else
            drawHero cx - ox, oy, 1
        End If
    End If
    drawParticles cx - ox, oy
    If freeMove Then drawFloats cx - ox, oy
    drawWater cx
    If gameState = ST_PLAY And popLife > 0 Then drawPopup cx

    Select Case gameState
        Case ST_TITLE: drawTitle
        Case ST_PLAY: drawHud
        Case ST_DEAD: drawHud: drawDeadScreen
        Case ST_WON: drawHud: drawWonScreen
        Case ST_END: drawEndScreen
    End Select
End Sub

Sub drawParallax (img As Long, offset As Single, y As Long)
    Dim o As Long
    o = Int(offset) Mod (SW * 2)
    _PutImage (-o, y), img
    _PutImage (SW * 2 - o, y), img
End Sub

'--- the disco: everything moves to discoBeat

' Beats since the song started. The attempt and the song start together and
' the hero never changes speed, so this also says where the hero is.
Function discoBeat!
    discoBeat! = discoTicks / BEAT_TICKS
End Function

' The lights follow the drums. At Mirror Ball they're off while only the clock
' ticks, come on with the kick drum, and go out for the breath the song takes
' before the verse; the other two go dark while the drums stop. On the title
' screen they're always on.
Function discoLights&
    Dim b As Single
    b = discoBeat
    ' (TRUE, not the comparison itself: in QBJS that can be 1, and Not 1 is true)
    discoLights& = FALSE
    If gameState <> ST_PLAY And gameState <> ST_DEAD Then discoLights& = TRUE
    If levelTheme = DISCO Then
        If b >= DROP_BEAT And (b < CUT_BEAT Or b >= VERSE_BEAT) Then discoLights& = TRUE
    ElseIf b < STOP_BEAT Or b >= BACK_BEAT Then
        discoLights& = TRUE
    End If
End Function

' When the lights come on with a flash.
Function flashBeat!
    If levelTheme = DISCO Then flashBeat! = DROP_BEAT Else flashBeat! = BACK_BEAT
End Function

Function discoColor~& (k As Long, a As Long)
    Select Case k Mod 5
        Case 0: discoColor~& = _RGBA32(255, 60, 170, a) ' pink
        Case 1: discoColor~& = _RGBA32(60, 210, 255, a) ' cyan
        Case 2: discoColor~& = _RGBA32(255, 200, 50, a) ' gold
        Case 3: discoColor~& = _RGBA32(160, 90, 255, a) ' violet
        Case Else: discoColor~& = _RGBA32(80, 240, 150, a) ' green
    End Select
End Function

' The club: rainbow arches on the far wall and a crowd in front, in the two
' wrapping strips the hills use, plus the sprites drawDisco moves about.
Sub bakeDisco
    Dim i As Long, k As Long, j As Long, x As Single, y As Single, h As Single, r As Single, c As _Unsigned Long
    farImg = _NewImage(SW * 2, SH, 32)
    _Dest farImg
    For i = 0 To 8
        x = i * 200
        For k = 0 To 4
            r = 92 - k * 16
            c = mixColor(discoColor(k * 2 + levelTheme, 255), th.skyBottom, .72)
            If k = 4 Then c = shade(th.skyBottom, .6)
            fillCircle x, 250, r, c
            Line (x - r, 250)-(x + r, SH - 1), c, BF
        Next
    Next

    nearImg = _NewImage(SW * 2, SH, 32)
    _Dest nearImg
    For i = 0 To 43
        h = 318 + hash01(i, 41) * 46: r = 9 + hash01(i, 42) * 3
        c = shade(th.hillNear, 1 + hash01(i, 43) * .5)
        For j = -1 To 1
            x = i * SW * 2 / 44 + hash01(i, 44) * 18 + j * SW * 2
            fillCircle x, h, r, c
            If i Mod 5 = 0 Then fillCircle x, h - 4, r + 6, c ' big hair
            fillCircle x, h + r + 14, r + 5, c
            Line (x - r - 5, h + r + 14)-(x + r + 5, SH - 1), c, BF
            If hash01(i, 45) > .45 Then ' one arm up, pointing at the ceiling
                k = 1: If hash01(i, 46) > .5 Then k = -1
                For y = 0 To 44
                    fillCircle x + k * (r + 2 + y * .35), h + r + 12 - y, 3, c
                Next
            End If
        Next
    Next

    If eqImg = 0 Then bakeDiscoSprites
    _Dest 0
End Sub

Sub bakeDiscoSprites
    Dim i As Long, k As Long, x As Single, y As Single, x1 As Single, w As Single, a As Single
    Dim nx As Single, ny As Single, nz As Single, u As Single, v As Single, lit As Single, col As Long

    ' equalizer bar: green at the bottom, then gold, then pink
    eqImg = _NewImage(EQ_W, EQ_H, 32)
    rawWrites eqImg, TRUE
    _Dest eqImg
    For i = 0 To EQ_H / 12 - 1
        k = 4: If i > 8 Then k = 2
        If i > 13 Then k = 0
        Line (4, EQ_H - 12 - i * 12)-Step(EQ_W - 9, 8), discoColor(k, 80), BF
    Next
    rawWrites eqImg, FALSE

    ' spotlight beams, fading out downwards, in four colours and five angles
    For k = 0 To 3
        For i = 0 To 4
            beamImg(k, i) = _NewImage(BEAM_W, BEAM_H, 32)
            rawWrites beamImg(k, i), TRUE
            _Dest beamImg(k, i)
            For y = 0 To BEAM_H - 1
                x1 = BEAM_W / 2 + (i - 2) * y * .13
                w = 4 + y * .1
                a = 1 - y / BEAM_H
                Line (x1 - w, y)-(x1 + w, y), discoColor(k, 62 * a)
                Line (x1 - w * .5, y)-(x1 + w * .5, y), discoColor(k, 92 * a)
            Next
            rawWrites beamImg(k, i), FALSE
        Next
    Next

    ' a speck of light thrown by the ball
    spotImg = _NewImage(14, 9, 32)
    rawWrites spotImg, TRUE
    _Dest spotImg
    For y = 0 To 8
        For x = 0 To 13
            a = 1 - ((x - 6.5) / 7) ^ 2 - ((y - 4) / 4.5) ^ 2
            If a > 0 Then PSet (x, y), _RGBA32(255, 250, 235, 130 * a)
        Next
    Next
    rawWrites spotImg, FALSE

    ' the mirror ball: tiles on a sphere, turning a quarter of a tile per
    ' frame; the glints repeat every four tiles, so the frames loop
    For i = 0 To BALL_FRAMES - 1
        ballImg(i) = _NewImage(BALL_R * 2, BALL_R * 2, 32)
        rawWrites ballImg(i), TRUE
        _Dest ballImg(i)
        For y = 0 To BALL_R * 2 - 1
            For x = 0 To BALL_R * 2 - 1
                nx = (x + .5 - BALL_R) / BALL_R: ny = (y + .5 - BALL_R) / BALL_R
                a = nx * nx + ny * ny
                If a < 1 Then
                    nz = Sqr(1 - a)
                    v = _Asin(ny) / 3.14159 * 13 + 20
                    w = Sqr(1 - ny * ny)
                    u = nx / w: If u > 1 Then u = 1
                    If u < -1 Then u = -1
                    u = _Asin(u) / 3.14159 * 12 + 20 - i / 4
                    lit = .3 + .45 * maxf(0, nz * .6 - ny * .6 - nx * .5)
                    lit = lit + .5 * hash01(Int(u) And 3, Int(v)) ^ 3
                    If u - Int(u) < .13 Or v - Int(v) < .13 Then lit = lit * .4
                    If lit > 1 Then lit = 1
                    col = 255: If a > .94 Then col = 255 * (1 - a) / .06
                    PSet (x, y), _RGBA32(225 * lit + 25, 215 * lit + 20, 245 * lit + 10, col)
                End If
            Next
        Next
        rawWrites ballImg(i), FALSE
    Next
End Sub

' Between the far wall and the level: equalizer, beams, mirror ball, crowd.
Sub drawDisco (cx As Long)
    Dim b As Single, n As Long, f As Single, pulse As Single, lights As Long
    Dim i As Long, id As Long, o As Long, h As Long, x As Single, y As Single
    b = discoBeat: n = Int(b): f = b - n
    pulse = Exp(-f * 4)
    lights = discoLights

    ' equalizer bars, a new height on every half beat
    o = Int(cx * .3)
    For i = 0 To SW \ EQ_W
        id = i + o \ EQ_W
        h = 1
        If lights Then h = 3 + Int((3 + 15 * hash01(id, Int(b * 2))) * Exp(-(b * 2 - Int(b * 2)) * .7))
        h = h * 12
        x = i * EQ_W - (o Mod EQ_W)
        _PutImage (x, 400 - h)-(x + EQ_W - 1, 399), eqImg, 0, (0, EQ_H - h)-(EQ_W - 1, EQ_H - 1)
    Next

    If lights Then
        ' the lamps swing to a new angle and colour on every beat
        For i = 0 To 3
            _PutImage (100 + i * 200 - BEAM_W / 2, 0), beamImg(Int(hash01(i, n) * 3.99), Int(hash01(n, i + 9) * 4.99))
        Next
        For i = 1 To 30
            x = hash01(i, 51) * (SW + 40) + discoTicks * (.6 + hash01(i, 52) * .7)
            x = x - Int(x / (SW + 40)) * (SW + 40) - 20
            _PutImage (x, 30 + hash01(i, 53) * 330), spotImg
        Next
    End If

    Line (SW / 2 - 1, 0)-(SW / 2, 60), _RGB32(120, 110, 140), BF
    i = 0: If lights Then i = (discoTicks \ 4) Mod BALL_FRAMES
    _PutImage (SW / 2 - BALL_R, 54), ballImg(i)
    If lights Then
        twinkle SW / 2 - 14, 74, discoTicks Mod 58
        twinkle SW / 2 + 12, 92, (discoTicks + 29) Mod 58
    End If

    ' the crowd bounces with the beat
    y = 0: If lights Then y = 9 * (1 - Abs(Sin(b * 3.14159)))
    drawParallax nearImg, cx * .45, y

    If Not lights Then
        Line (0, 0)-(SW - 1, SH - 1), _RGBA32(6, 2, 16, 150 - 35 * pulse), BF
    ElseIf b >= flashBeat And b < flashBeat + 2 And gameState = ST_PLAY Then
        ' the drop: one flash as the lights come on
        Line (0, 0)-(SW - 1, SH - 1), _RGBA32(255, 235, 255, 150 * Exp(-(b - flashBeat) * 3)), BF
    End If
End Sub

' The top of every floor and step is a light panel: a new colour on each
' beat, bright at first and fading until the next.
Sub drawDanceFloor (cx As Long, oy As Long)
    Dim c As Long, r As Long, c1 As Long, t As Long, a As Long, h As Long, b As Single, n As Long
    b = discoBeat: n = Int(b)
    If discoLights Then a = 80 + 130 * Exp(-(b - n) * 2.5) Else a = 25 + 45 * Exp(-(b - n) * 5)
    c1 = Int(cx / TILE) - 1
    For c = c1 To c1 + SW \ TILE + 3
        For r = 1 To ROWS - 1
            t = tileAt(c, r)
            If t = T_GROUND Or t = T_PLANK Then
                If tileAt(c, r - 1) <> T_GROUND And tileAt(c, r - 1) <> T_PAD Then
                    h = TILE - 6: If t = T_PLANK Then h = 5
                    Line (c * TILE - cx + 2, r * TILE + oy + 3)-Step(TILE - 5, h - 1), discoColor(Int(hash01(c, r + n * 7) * 4.99), a), BF
                End If
            End If
        Next
    Next
End Sub

Sub updateClouds
    Dim i As Long
    For i = 1 To 8
        clouds(i).x = clouds(i).x - clouds(i).speed
    Next
End Sub

Sub drawClouds (cx As Long)
    Dim i As Long, x As Single, w As Single
    If th.jungle Or th.disco Then Exit Sub ' no sky to see under the canopy, or indoors
    For i = 1 To 8
        x = clouds(i).x - cx * .3
        x = x - Int(x / (SW * 2)) * SW * 2 - 200
        w = clouds(i).w
        Line (x, clouds(i).y)-Step(w, 14), _RGBA32(255, 255, 255, 70), BF
        Line (x + w * .15, clouds(i).y - 8)-Step(w * .5, 8), _RGBA32(255, 255, 255, 70), BF
        Line (x + w * .1, clouds(i).y + 14)-Step(w * .8, 6), _RGBA32(255, 255, 255, 40), BF
    Next
End Sub

Sub drawWater (cx As Long)
    Dim x As Long, y As Single
    Line (0, WATER_Y)-(SW - 1, SH - 1), _RGBA32(_Red32(th.water), _Green32(th.water), _Blue32(th.water), 210), BF
    For x = 0 To SW Step 16
        y = WATER_Y + Sin((x + cx + frameCount * 2) / 30) * 2
        Line (x, y)-Step(9, 1), _RGBA32(255, 255, 255, 110), BF
    Next
End Sub

Sub drawDynamicTiles (cx As Long, oy As Long)
    Dim c As Long, r As Long, t As Long, x As Single, y As Single
    Dim c1 As Long, c2 As Long, b As Single, p As Single

    c1 = Int(cx / TILE) - 1
    c2 = c1 + SW \ TILE + 3
    For c = c1 To c2
        For r = 0 To ROWS - 1
            t = tileAt(c, r)
            If t = T_LAVA Then
                If liquidSurface(c, r) Then drawLiquidTop c * TILE - cx, r * TILE + oy, c, r
            ElseIf t >= T_GEM Then
                x = c * TILE - cx: y = r * TILE + oy
                Select Case t
                    Case T_GEM
                        If (hero.gemMask And (2 ^ gemIndex(c, r))) = 0 Or gameState = ST_TITLE Then
                            b = Sin(frameCount / 10 + c) * 3
                            p = 1 + Sin(frameCount / 9 + c) * .1
                            putCentered glow(GLOW_CYAN), x + TILE / 2, y + TILE / 2 + b, p, p
                            putCentered sprGem, x + TILE / 2, y + TILE / 2 + b, 1, 1
                            twinkle x + TILE / 2 - 4, y + TILE / 2 + b - 6, (frameCount + c * 17) Mod 90
                        End If
                    Case T_FUEL
                        If (hero.gemMask And (2 ^ gemIndex(c, r))) = 0 Or gameState = ST_TITLE Then
                            b = Sin(frameCount / 11 + c) * 2
                            p = 1 + Sin(frameCount / 9 + c) * .1
                            putCentered glow(GLOW_ORANGE), x + TILE / 2, y + TILE / 2 + b, p * .8, p * .8
                            putCentered sprFuel, x + TILE / 2, y + TILE / 2 + b, 1, 1
                        End If
                    Case T_TOGGLEA, T_TOGGLEB
                        drawToggleSpike x, y, t
                    Case T_CROC
                        ' one sprite per croc, drawn from its left tile
                        If tileAt(c - 1, r) <> T_CROC Then _PutImage (x - 2, y - 20), sprCroc(crocFrame)
                    Case T_PAD
                        ' pressed in by the hero, then wobbles back
                        b = 0: p = frameCount - padFrame
                        If padFrame > 0 And r = padR And Abs(c - padC) <= 1 And p < 30 Then b = 6 * Exp(-p / 7) * Cos(p * .55)
                        _PutImage (x, y + Int(b)), sprPad
                    Case T_SWITCH
                        If (hero.openMask And 2 ^ gemIndex(c, r)) = 0 Or gameState = ST_TITLE Then
                            p = 1 + Sin(frameCount / 9) * .1
                            putCentered glow(GLOW_YELLOW), x + TILE / 2, y + TILE / 2, p, p
                            putCentered sprSwitchOn, x + TILE / 2, y + TILE / 2, 1, 1
                        Else
                            putCentered sprSwitchOff, x + TILE / 2, y + TILE / 2, 1, 1
                        End If
                    Case T_BARRIER
                        If (hero.openMask And 2 ^ gemIndex(c, r)) = 0 Or gameState = ST_TITLE Then
                            _PutImage (x + 2, y), sprBarrier
                        Else
                            Line (x + 2, y)-Step(TILE - 5, TILE - 1), _RGBA32(255, 210, 60, 40), B
                        End If
                    Case T_TELEIN, T_TELEOUT
                        p = 1 + Sin(frameCount / 7 + c) * .12
                        putCentered glow(GLOW_PURPLE), x + TILE / 2, y + TILE / 2 - 3, p * 1.1, p * 1.3
                        putCentered sprPortal, x + TILE / 2, y + TILE / 2 - 3, 1 + (p - 1) * .3, 1 + (p - 1) * .3
                    Case T_JET, T_WINGS, T_NORMAL
                        If (hero.gemMask And (2 ^ gemIndex(c, r))) = 0 Or gameState = ST_TITLE Then
                            drawModeOrb x + TILE / 2, y + TILE / 2 + Sin(frameCount / 12 + c) * 2, t
                        End If
                    Case T_GOAL
                        drawGoal x, y
                End Select
            End If
        Next
    Next
End Sub

' Lava or tar with open air above it: the surface of a pool.
Function liquidSurface& (c As Long, r As Long)
    Dim t As Long
    t = tileAt(c, r - 1)
    liquidSurface& = (t <> T_LAVA) And (t <> T_GROUND)
End Function

' The surface of a lava or tar pool, like the water: two slow sine waves
' across it, a bright crust on top, and now and then a bubble that swells and
' pops. Tar is darker, slower and lazier than lava. (Looks only; the tile is
' deadly from its top edge whatever the waves are doing.)
Sub drawLiquidTop (x As Single, y As Single, c As Long, r As Long)
    Dim i As Long, w As Long, px As Single, s As Single, top As Single
    Dim body As _Unsigned Long, crust As _Unsigned Long, glowC As _Unsigned Long, b As Long, period As Long
    Dim bx As Single, rad As Single
    If th.jungle Then
        body = _RGB32(34, 30, 36): crust = _RGB32(86, 80, 92): glowC = _RGB32(58, 52, 62): period = 200
    Else
        body = _RGB32(214, 64, 30): crust = _RGB32(255, 220, 120): glowC = _RGB32(255, 168, 48): period = 130
    End If
    For i = 0 To TILE - 1 Step 2
        w = 2: If i + w > TILE Then w = TILE - i
        px = c * TILE + i
        If th.jungle Then
            s = Sin(px / 16 + frameCount / 26) * 1.3 + Sin(px / 7 - frameCount / 37) * .5
        Else
            s = Sin(px / 13 + frameCount / 15) * 1.7 + Sin(px / 6 - frameCount / 10) * .6
        End If
        top = y + 3 + s
        Line (x + i, top)-(x + i + w - 1, y + LIQUID_TOP), body, BF
        Line (x + i, top + 2)-(x + i + w - 1, top + 3), glowC, BF
        Line (x + i, top)-(x + i + w - 1, top + 1), crust, BF
    Next
    ' a bubble: swells for 24 ticks, then pops into a few droplets
    b = (frameCount + Int(hash01(c, r) * 997)) Mod period
    bx = x + 5 + hash01(r, c) * 14
    If b < 24 Then
        rad = 1 + b / 24 * 3
        fillCircle bx, y + 3, rad, crust
        fillCircle bx, y + 3, rad - 1, glowC
    ElseIf b < 34 Then
        b = b - 24
        Line (bx - 2 - b * .5, y + 1 - b * .6 + b * b * .06)-Step(1, 1), crust, BF
        Line (bx + 1 + b * .5, y + 1 - b * .6 + b * b * .06)-Step(1, 1), crust, BF
        Line (bx, y - b * .9 + b * b * .08)-Step(1, 1), crust, BF
    End If
End Sub

' Mode pickups, each with its own shape so they read at a glance:
' jetpack = orange orb with a pack and flame, wings = green orb with wings
' sticking out, on foot = pale blue arrow pointing down at the ground.
Sub drawModeOrb (x As Single, y As Single, t As Long)
    Dim pulse As Single, f As Single
    pulse = 1 + Sin(frameCount / 8) * .1
    Select Case t
        Case T_JET
            putCentered glow(GLOW_ORANGE), x, y, pulse, pulse
            f = .75 + Rnd * .35 ' flicker
            _PutImage (x - 4, y + 3)-(x + 4, y + 3 + 13 * f), sprFlame
            putCentered sprJet, x, y, 1, 1
        Case T_WINGS
            putCentered glow(GLOW_GREEN), x, y, pulse, pulse
            f = .55 + .45 * (.5 + .5 * Sin(frameCount / 5)) ' flap
            _PutImage (x - 22, y - 1 - 8 * f)-(x - 5, y - 1 + 8 * f), sprWingL
            _PutImage (x + 5, y - 1 - 8 * f)-(x + 22, y - 1 + 8 * f), sprWingR
            putCentered sprWingsBody, x, y, 1, 1
        Case Else
            putCentered glow(GLOW_BLUE), x, y, pulse, pulse
            putCentered sprFoot, x, y, 1, 1
    End Select
End Sub

' Jaws start opening a little before they're dangerous and finish shutting
' after they're safe again, so they never look safer than they are.
Function crocFrame&
    Dim ph As Long
    ph = Int(hero.clock + .001) Mod CROC_PERIOD
    If ph >= CROC_OPEN_AT Then
        crocFrame& = 2
    ElseIf ph >= CROC_OPEN_AT - 10 Or ph < 6 Then
        crocFrame& = 1
    Else
        crocFrame& = 0
    End If
End Function

' Vines: a rope from the anchor to the tip, a few leaves, and the branch.
Sub drawVines (cx As Long, oy As Long)
    Dim v As Long, tx As Single, ty As Single, ax As Single, ay As Single, i As Long, f As Single
    Dim lx As Single, ly As Single, k As Single
    For v = 1 To nVines
        ax = vineAX(v) - cx: ay = vineAY(v) + oy
        If ax > -200 And ax < SW + 200 Then
            k = vinePhase(hero, v, Int(hero.clock + .001))
            If v = hero.vine Then k = hero.vineT
            tx = vineTipX(v, k) - cx: ty = vineTipY(v, k) + oy
            Line (ax - 1, ay)-(tx - 1, ty), _RGB32(60, 84, 30)
            Line (ax, ay)-(tx, ty), _RGB32(96, 128, 44)
            Line (ax + 1, ay)-(tx + 1, ty), _RGB32(76, 104, 36)
            For i = 1 To 4
                f = i / 5
                lx = ax + (tx - ax) * f: ly = ay + (ty - ay) * f
                If i Mod 2 = 0 Then
                    _PutImage (lx, ly - 4), sprLeaf
                Else
                    _PutImage (lx, ly - 4)-(lx - 11, ly + 3), sprLeaf
                End If
            Next
            _PutImage (ax - BOUGH_X, ay - BOUGH_Y), sprClump
        End If
    Next
End Sub

' Dotted line where the previous attempt ended, with its percentage.
Sub drawAttemptMark (cx As Long, oy As Long)
    Dim x As Single, y As Long, s As String
    If markX < 0 Then Exit Sub
    x = Int(markX - cx)
    If x < -40 Or x > SW + 40 Then Exit Sub
    For y = 30 To SH - 1 Step 10
        Line (x, y + oy)-Step(1, 5), _RGBA32(255, 255, 255, 150), BF
    Next
    s = LTrim$(Str$(markPct)) + "%"
    textAt s, x - _PrintWidth(s) / 2, 30 - 16 + oy, _RGBA32(255, 255, 255, 200)
End Sub

' Toggle spikes slide: they rise just before they become dangerous and sink
' just after they stop being dangerous, so what you see is never safer than
' what the physics does.
Sub drawToggleSpike (x As Single, y As Single, t As Long)
    Dim shift As Long
    shift = Int((1 - toggleVisual(t)) * 18)
    If shift < 18 Then _PutImage (x, y + shift)-(x + TILE - 1, y + TILE - 1), sprSpikeUp, 0, (0, 0)-(TILE - 1, TILE - 1 - shift)
    ' the base plate always shows; the spikes sink into it
    _PutImage (x, y + 20)-(x + TILE - 1, y + TILE - 1), sprSpikeUp, 0, (0, 20)-(TILE - 1, TILE - 1)
End Sub

Function toggleVisual! (t As Long)
    Const MOVE = 8
    Dim rel As Single, period As Single, up As Single
    up = toggleLen
    period = up * 2
    rel = Int(hero.clock + .001)
    If t = T_TOGGLEB Then rel = rel + up
    rel = rel - Int(rel / period) * period
    If rel < up Then
        toggleVisual! = 1 ' dangerous
    ElseIf rel < up + MOVE Then
        toggleVisual! = 1 - (rel - up) / MOVE ' sinking, already safe
    ElseIf rel >= period - MOVE Then
        toggleVisual! = (rel - (period - MOVE)) / MOVE ' rising, not dangerous yet
    Else
        toggleVisual! = 0
    End If
End Function

' A brief four-point sparkle; age counts up, visible for the first 12.
Sub twinkle (x As Single, y As Single, age As Long)
    Dim a As Long, s As Single
    If age >= 12 Then Exit Sub
    s = Sin(age / 12 * 3.1416)
    a = 230 * s
    Line (x - 4 * s, y)-(x + 4 * s, y), _RGBA32(255, 255, 255, a)
    Line (x, y - 4 * s)-(x, y + 4 * s), _RGBA32(255, 255, 255, a)
End Sub

' Draw img centred on (x, y), scaled by sx, sy.
Sub putCentered (img As Long, x As Single, y As Single, sx As Single, sy As Single)
    Dim w As Single, h As Single
    w = _Width(img) * sx: h = _Height(img) * sy
    If w < 1 Or h < 1 Then Exit Sub
    _PutImage (x - w / 2, y - h / 2)-(x + w / 2 - 1, y + h / 2 - 1), img
End Sub

Sub drawGoal (x As Single, y As Single)
    Dim i As Long, w As Single, fy As Single
    Line (x + 2, y - 70)-Step(3, 70 + TILE - 1), _RGB32(240, 240, 240), BF
    Line (x + 2, y - 70)-Step(3, 70 + TILE - 1), _RGB32(60, 60, 80), B
    For i = 0 To 30
        fy = y - 68 + Sin(frameCount / 6 - i / 5) * 2
        If ((i \ 6) Mod 2) = 0 Then
            Line (x + 6 + i, fy)-Step(0, 9), _RGB32(30, 30, 40)
            Line (x + 6 + i, fy + 10)-Step(0, 9), _RGB32(250, 250, 250)
        Else
            Line (x + 6 + i, fy)-Step(0, 9), _RGB32(250, 250, 250)
            Line (x + 6 + i, fy + 10)-Step(0, 9), _RGB32(30, 30, 40)
        End If
    Next
End Sub

' vis < 1 is used by teleports (see below).
Sub drawHero (cx As Long, oy As Long, vis As Single)
    Dim f As Long, x As Single, y As Single, w As Single, h As Single, q As Long
    Dim sy As Single, r As Long, c As Long, sx1 As Single, sx2 As Single
    Dim bx As Single, gy As Single, fl As Single, fs As Long
    fs = 1
    If freeMove And hero.facing < 0 Then fs = -1

    ' shadow on the first floor below the hero; it shrinks and fades as the
    ' hero gets higher above it (gone by about 5 tiles up)
    For r = Int((hero.y + HERO_H) / TILE) To ROWS - 1
        If r >= 0 Then
            c = Int((hero.x + HERO_W / 2) / TILE)
            If isSolid(hero, c, r) Or tileAt(c, r) = T_PLANK Then
                sy = r * TILE
                fl = 1 - (sy - (hero.y + HERO_H)) / (TILE * 5)
                If fl < .25 Then fl = .25
                If fl > 1 Then fl = 1
                w = (HERO_W / 2 - 2) * fl
                sx1 = hero.x + HERO_W / 2 - w: sx2 = hero.x + HERO_W / 2 + w
                Line (sx1 - cx, sy + 2 + oy)-(sx2 - cx, sy + 4 + oy), _RGBA32(0, 0, 0, 20 + 40 * fl), BF
                Exit For
            End If
        End If
    Next

    If hero.vine > 0 Then
        f = 6 ' hanging on: arms-up pose
    ElseIf hero.grounded Then
        If gameState <> ST_PLAY Then
            f = 8
        ElseIf freeMove Then
            ' run cycle follows the distance walked; stand still = idle
            If Abs(hero.xv) < .4 Then f = 8 Else f = Int(hero.x / 16) Mod 6
        Else
            f = (frameCount \ 4) Mod 6
        End If
    ElseIf hero.yv < -1 Then
        f = 6
    Else
        f = 7
    End If
    q = Int(squash / .2 + .5) + HERO_SQ \ 2 ' squash > 0 = landing, < 0 = take-off
    If q < 0 Then q = 0
    If q > HERO_SQ - 1 Then q = HERO_SQ - 1

    ' bottom middle of the hero on screen; y = roughly the top of its head
    bx = hero.x + HERO_W / 2 - cx: gy = hero.y + HERO_H + oy
    x = bx - 10: y = gy - 21

    ' worn power-ups go behind the hero
    If vis >= 1 And hero.mode = MODE_JET Then
        If hero.thrust Then
            fl = .7 + Rnd * .4
            _PutImage (bx - 13 * fs, gy - 6)-(bx - 7 * fs, gy - 6 + 12 * fl), sprFlame
        End If
        _PutImage (bx - 15 * fs, gy - 19)-(bx - 7 * fs, gy - 6), sprPack
    ElseIf vis >= 1 And hero.mode = MODE_WINGS Then
        fl = .35 + .65 * (.5 + .5 * Sin(frameCount / 3)) ' flap
        _PutImage (bx - 20 * fs, gy - 15 - 7 * fl)-(bx - 4 * fs, gy - 15 + 7 * fl), sprWingL
    End If

    ' vis < 1 squeezes the hero into a thin, tall sliver (teleports)
    w = 28 * vis
    h = 28 * (1 + (1 - vis) * .8)
    ' facing left: swapping the x corners mirrors the image
    If w >= 1 Then _PutImage (bx - (w / 2 - .5) * fs, gy - h)-(bx + (w / 2 - .5) * fs, gy - 1), heroImg(f * HERO_SQ + q)
    If vis < 1 Then Exit Sub

    ' free move: a bobbing arrow when standing in a portal you can enter
    If freeMove Then
        c = Int((hero.x + HERO_W / 2) / TILE): r = Int((hero.y + HERO_H / 2) / TILE)
        If tileAt(c, r) = T_TELEIN Or tileAt(c, r) = T_TELEOUT Then
            If teleCol(c, r) >= 0 Then
                sy = y - 16 + Sin(frameCount / 6) * 2
                fillTri bx, sy, 5, sy + 5, _RGB32(230, 170, 255)
                Line (bx - 1.5, sy + 5)-Step(3, 4), _RGB32(230, 170, 255), BF
            End If
        End If
    End If

    ' spare air jumps
    For c = 1 To hero.airJumps
        putCentered sprGem, bx - (hero.airJumps - 1) * 6 + (c - 1) * 12, y - 6, .45, .45
    Next
    w = 20
    ' fuel gauge: a bar that stretches past full when you carry extra
    If hero.mode = MODE_JET Then
        Line (x + w / 2 - 13, y - 18)-Step(26 * fuelBarScale(hero.fuel), 4), _RGB32(50, 30, 24), BF
        Line (x + w / 2 - 12, y - 17)-Step(26 * fuelBarScale(hero.fuel) - 2, 2), _RGB32(70, 44, 36), BF
        If hero.fuel * 26 / JET_FUEL > 2 Then Line (x + w / 2 - 12, y - 17)-Step(26 * hero.fuel / JET_FUEL - 2, 2), _RGB32(255, 160, 60), BF
    End If
    ' wings timer: a shrinking bar that blinks near the end
    If hero.mode = MODE_WINGS Then
        If hero.wingTicks > 40 Or (frameCount \ 4) Mod 2 = 0 Then
            Line (x + w / 2 - 13, y - 18)-Step(26, 4), _RGB32(30, 50, 40), BF
            Line (x + w / 2 - 12, y - 17)-Step(24 * hero.wingTicks / WING_TICKS, 2), _RGB32(150, 250, 170), BF
        End If
    End If
End Sub

' A column of light on the hero; strength 0..1.
Sub drawBeam (cx As Long, oy As Long, strength As Single)
    Dim x As Single, top As Single, bot As Single
    x = hero.x + HERO_W / 2 - cx
    bot = hero.y + HERO_H + oy
    top = bot - 90
    Line (x - 9, top)-(x + 9, bot), _RGBA32(220, 120, 255, 70 * strength), BF
    Line (x - 4, top)-(x + 4, bot), _RGBA32(255, 230, 255, 120 * strength), BF
End Sub

Sub drawPopup (cx As Long)
    Dim x As Single, y As Single, a As Long, age As Long, w As Single
    age = POP_TICKS - popLife
    a = 255
    If age < 6 Then a = 255 * age / 6
    If popLife < 25 Then a = 255 * popLife / 25
    x = hero.x + HERO_W / 2 - cx
    y = hero.y - 40 - age * .3
    If y < 60 Then y = 60
    w = _PrintWidth(popHint) / 2 + 4
    If w < _PrintWidth(popText) + 4 Then w = _PrintWidth(popText) + 4
    If x < w Then x = w
    If x > SW - w Then x = SW - w
    bigText popText, x, y, 2, _RGBA32(_Red32(popColor), _Green32(popColor), _Blue32(popColor), a)
    If popHint <> "" Then
        x = x - _PrintWidth(popHint) / 2
        _PrintMode _KeepBackground
        Color _RGBA32(30, 26, 46, a)
        _PrintString (x + 1, y + 19), popHint
        Color _RGBA32(255, 255, 255, a)
        _PrintString (x, y + 18), popHint
    End If
End Sub

Sub sparkle (x As Single, y As Single)
    spawnParticle x + (Rnd - .5) * 16, y + (Rnd - .5) * 24, (Rnd - .5) * .6, -Rnd * 1.5 - .5, 18, 2, _RGB32(240, 190, 255)
End Sub

'=============================================================================
' SPRITES
' Spikes and pickups are drawn once at startup into small images with smooth
' edges: every pixel measures how far it is from each shape's edge and the
' layers are blended by hand. Each frame then only needs _PutImage.
'=============================================================================

Sub initSprites
    Dim k As Long
    For k = 0 To 2
        sprCroc(k) = makeCroc(k / 2)
        rawWrites sprCroc(k), FALSE
    Next
    sprLeaf = makeLeaf: rawWrites sprLeaf, FALSE
    sprClump = makeClump: rawWrites sprClump, FALSE
    sprSpikeUp = makeSpike(FALSE)
    sprSpikeDown = makeSpike(TRUE)
    sprGem = makeGem
    sprJet = makeJetOrb
    sprFlame = makeFlame
    sprWingsBody = makeWingsOrb
    sprWingL = makeWing(FALSE)
    sprWingR = makeWing(TRUE)
    sprFoot = makeFootOrb
    sprSwitchOn = makeSwitch(TRUE)
    sprSwitchOff = makeSwitch(FALSE)
    sprPortal = makePortal
    sprBarrier = makeBarrier
    sprFuel = makeFuel
    sprPad = makePad: rawWrites sprPad, FALSE
    sprStar = makeStar: rawWrites sprStar, FALSE
    glow(GLOW_CYAN) = makeGlow(_RGB32(120, 230, 255))
    glow(GLOW_ORANGE) = makeGlow(_RGB32(255, 150, 60))
    glow(GLOW_GREEN) = makeGlow(_RGB32(130, 240, 150))
    glow(GLOW_BLUE) = makeGlow(_RGB32(170, 210, 255))
    glow(GLOW_PURPLE) = makeGlow(_RGB32(210, 120, 255))
    glow(GLOW_YELLOW) = makeGlow(_RGB32(255, 220, 90))

    Dim i As Long
    rawWrites sprSpikeUp, FALSE: rawWrites sprSpikeDown, FALSE: rawWrites sprGem, FALSE
    rawWrites sprJet, FALSE: rawWrites sprFlame, FALSE: rawWrites sprWingsBody, FALSE
    rawWrites sprWingL, FALSE: rawWrites sprWingR, FALSE: rawWrites sprFoot, FALSE
    rawWrites sprSwitchOn, FALSE: rawWrites sprSwitchOff, FALSE: rawWrites sprPortal, FALSE: rawWrites sprBarrier, FALSE: rawWrites sprFuel, FALSE
    For i = 1 To 6: rawWrites glow(i), FALSE: Next
End Sub

' QB64 blends semi-transparent pixels into an empty image as if it were
' black, which leaves dark fringes on soft edges, so while building an image
' we write pixels as-is, then switch blending back on (QB64 uses the source
' image's setting when it _PutImage's it). The browser canvas in QBJS gets
' this right by itself, so QBJS skips it.
Sub rawWrites (img As Long, raw As Long)
$If WEB Then
$Else
    If raw Then _DontBlend img Else _Blend img
$End If
End Sub

Function newSprite& (w As Long, h As Long)
    Dim img As Long
    img = _NewImage(w, h, 32)
    rawWrites img, TRUE
    _Dest img
    newSprite& = img
End Function

'--- per-pixel blending: pxBegin, then pxLayer from back to front, then pxEnd

Sub pxBegin
    accR = 0: accG = 0: accB = 0: accA = 0
End Sub

' Paint colour c over the current pixel with coverage cv (0..1).
Sub pxLayer (c As _Unsigned Long, cv As Single)
    Dim a As Single, keep As Single, outA As Single
    If cv <= 0 Then Exit Sub
    a = _Alpha32(c) / 255 * cv
    If a > 1 Then a = 1
    keep = accA * (1 - a)
    outA = a + keep
    If outA <= 0 Then Exit Sub
    accR = (_Red32(c) * a + accR * keep) / outA
    accG = (_Green32(c) * a + accG * keep) / outA
    accB = (_Blue32(c) * a + accB * keep) / outA
    accA = outA
End Sub

Sub pxEnd (x As Long, y As Long)
    If accA > .004 Then PSet (x, y), _RGBA32(accR, accG, accB, accA * 255)
End Sub

' How much of a pixel a shape covers, from the signed distance to its edge
' (negative = inside). This one-pixel ramp is what makes the edges smooth.
' Distances are in sprite units, covScale pixels each (normally 1).
Function cov! (dd As Single)
    Dim d As Single
    d = dd * covScale
    If d <= -.5 Then
        cov! = 1
    ElseIf d >= .5 Then
        cov! = 0
    Else
        cov! = .5 - d
    End If
End Function

'--- signed distances to shapes

Function sdCircle! (px As Single, py As Single, cx As Single, cy As Single, r As Single)
    sdCircle! = Sqr((px - cx) * (px - cx) + (py - cy) * (py - cy)) - r
End Function

' Box centred on (cx, cy), half sizes hw x hh, corners rounded by rad.
Function sdBox! (px As Single, py As Single, cx As Single, cy As Single, hw As Single, hh As Single, rad As Single)
    Dim qx As Single, qy As Single, ox As Single, oy As Single, m As Single
    qx = Abs(px - cx) - hw + rad: qy = Abs(py - cy) - hh + rad
    ox = qx: oy = qy
    If ox < 0 Then ox = 0
    If oy < 0 Then oy = 0
    m = qx
    If qy > m Then m = qy
    If m > 0 Then m = 0
    sdBox! = Sqr(ox * ox + oy * oy) + m - rad
End Function

' Ellipse starting at (ax, ay) along angle ang, length ln, half-thickness th.
Function sdFeather! (px As Single, py As Single, ax As Single, ay As Single, ang As Single, ln As Single, th As Single)
    Dim dx As Single, dy As Single, mx As Single, my As Single, u As Single, v As Single
    dx = Cos(ang): dy = Sin(ang)
    mx = px - (ax + dx * ln / 2): my = py - (ay + dy * ln / 2)
    u = (mx * dx + my * dy) / (ln / 2)
    v = (-mx * dy + my * dx) / th
    sdFeather! = (Sqr(u * u + v * v) - 1) * th
End Function

Sub setPoly3 (x1 As Single, y1 As Single, x2 As Single, y2 As Single, x3 As Single, y3 As Single)
    polyN = 3
    polyX(1) = x1: polyY(1) = y1: polyX(2) = x2: polyY(2) = y2: polyX(3) = x3: polyY(3) = y3
    fixPolyOrient
End Sub

Sub setPoly5 (x1 As Single, y1 As Single, x2 As Single, y2 As Single, x3 As Single, y3 As Single, x4 As Single, y4 As Single, x5 As Single, y5 As Single)
    polyN = 5
    polyX(1) = x1: polyY(1) = y1: polyX(2) = x2: polyY(2) = y2: polyX(3) = x3: polyY(3) = y3
    polyX(4) = x4: polyY(4) = y4: polyX(5) = x5: polyY(5) = y5
    fixPolyOrient
End Sub

' Make sdPoly negative inside, whichever way round the points were given.
Sub fixPolyOrient
    Dim i As Long, cx As Single, cy As Single
    For i = 1 To polyN
        cx = cx + polyX(i): cy = cy + polyY(i)
    Next
    polyOrient = 1
    If sdPoly(cx / polyN, cy / polyN) > 0 Then polyOrient = -1
End Sub

' Distance to a convex polygon (exact inside and near the edges, which is
' all the edge smoothing needs).
Function sdPoly! (px As Single, py As Single)
    Dim i As Long, j As Long, ex As Single, ey As Single, d As Single, m As Single
    m = -1000000000
    For i = 1 To polyN
        j = i Mod polyN + 1
        ex = polyX(j) - polyX(i): ey = polyY(j) - polyY(i)
        d = ((px - polyX(i)) * ey - (py - polyY(i)) * ex) / Sqr(ex * ex + ey * ey) * polyOrient
        If d > m Then m = d
    Next
    sdPoly! = m
End Function

' Shading for a ball of radius r centred at (cx, cy), lit from the top left.
Function sphereShade~& (c As _Unsigned Long, px As Single, py As Single, cx As Single, cy As Single, r As Single)
    Dim nx As Single, ny As Single, t As Single, lam As Single, f As Single, spec As Single
    Dim rr As Single, gg As Single, bb As Single
    nx = (px - cx) / r: ny = (py - cy) / r
    t = 1 - nx * nx - ny * ny
    If t < 0 Then t = 0
    lam = -.45 * nx - .55 * ny + .7 * Sqr(t)
    If lam < 0 Then lam = 0
    f = .5 + .65 * lam
    spec = (lam ^ 20) * .8
    rr = _Red32(c) * f + 255 * spec: gg = _Green32(c) * f + 255 * spec: bb = _Blue32(c) * f + 255 * spec
    If rr > 255 Then rr = 255
    If gg > 255 Then gg = 255
    If bb > 255 Then bb = 255
    sphereShade~& = _RGB32(rr, gg, bb)
End Function

'--- the sprites

' Steel spikes for one tile: a big spike with two small ones behind it, on a
' base plate, lit from the left. flip = the hanging version.
Function makeSpike& (flip As Long)
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, t As Single
    Dim ink As _Unsigned Long, lit As _Unsigned Long, shd As _Unsigned Long
    ink = _RGB32(36, 36, 52)
    img = newSprite(TILE, TILE)
    For py = 0 To TILE - 1
        For px = 0 To TILE - 1
            X = px + .5: Y = py + .5
            If flip Then Y = TILE - Y
            t = (Y - 4) / 18
            lit = mixColor(_RGB32(238, 242, 250), _RGB32(170, 176, 198), t)
            shd = mixColor(_RGB32(150, 156, 180), _RGB32(92, 96, 120), t)
            pxBegin
            setPoly3 5, 11, 1, 22.5, 9.5, 22.5
            d = sdPoly(X, Y)
            pxLayer ink, cov(d)
            If X < 5 Then pxLayer lit, cov(d + 1) Else pxLayer shd, cov(d + 1)
            setPoly3 20, 11, 15.5, 22.5, 24, 22.5
            d = sdPoly(X, Y)
            pxLayer ink, cov(d)
            If X < 20 Then pxLayer lit, cov(d + 1) Else pxLayer shd, cov(d + 1)
            setPoly3 12.5, 2.5, 4.5, 22.5, 20.5, 22.5
            d = sdPoly(X, Y)
            pxLayer ink, cov(d)
            If X < 12.5 Then pxLayer lit, cov(d + 1) Else pxLayer shd, cov(d + 1)
            pxLayer _RGBA32(255, 255, 255, 70), cov(Abs(X - 12.5) - .4) * cov(d + 2)
            pxLayer _RGBA32(255, 255, 255, 230), cov(sdCircle(X, Y, 11.3, 8.5, .9))
            d = sdBox(X, Y, 12.5, 23, 11.5, 2, 1)
            pxLayer ink, cov(d)
            pxLayer mixColor(_RGB32(128, 134, 156), _RGB32(76, 80, 100), (Y - 21.5) / 3), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeSpike& = img
End Function

' Cut diamond: lighter crown facets on top, darker pavilion below.
Function makeGem&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    Dim c As _Unsigned Long, xl As Single, xr As Single
    img = newSprite(20, 24)
    For py = 0 To 23
        For px = 0 To 19
            X = px + .5: Y = py + .5
            pxBegin
            setPoly5 6, 2, 14, 2, 19, 8.5, 10, 22.5, 1, 8.5
            d = sdPoly(X, Y)
            pxLayer _RGB32(24, 64, 112), cov(d)
            If Y < 8.5 Then
                If X < 6.5 Then
                    c = _RGB32(214, 250, 255)
                ElseIf X > 13.5 Then
                    c = _RGB32(112, 202, 246)
                Else
                    c = _RGB32(172, 238, 255)
                End If
            Else
                xl = 5 + (Y - 8.5) / 14 * 5: xr = 15 - (Y - 8.5) / 14 * 5
                If X < xl Then
                    c = _RGB32(96, 192, 242)
                ElseIf X > xr Then
                    c = _RGB32(40, 132, 210)
                Else
                    c = _RGB32(70, 166, 232)
                End If
            End If
            pxLayer c, cov(d + 1)
            pxLayer _RGBA32(255, 255, 255, 110), cov(Abs(Y - 8.5) - .5) * cov(d + 1.5)
            pxLayer _RGBA32(255, 255, 255, 240), cov(sdCircle(X, Y, 6.5, 5, 1.2))
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeGem& = img
End Function

' Five-pointed gold star: the inner pentagon plus a triangle per point,
' darker on the right half of each point for a folded look.
Function makeStar&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, e As Single
    Dim k As Long, a As Single, ox(0 To 4) As Single, oy(0 To 4) As Single
    Dim ix(0 To 4) As Single, iy(0 To 4) As Single, j As Long, side As Long, ds As Single
    For k = 0 To 4
        a = -1.5707963 + k * 1.2566371
        ox(k) = 10 + 9.5 * Cos(a): oy(k) = 10.5 + 9.5 * Sin(a)
        a = a + .6283185
        ix(k) = 10 + 4 * Cos(a): iy(k) = 10.5 + 4 * Sin(a)
    Next
    img = newSprite(20, 20)
    For py = 0 To 19
        For px = 0 To 19
            X = px + .5: Y = py + .5
            setPoly5 ix(0), iy(0), ix(1), iy(1), ix(2), iy(2), ix(3), iy(3), ix(4), iy(4)
            d = sdPoly(X, Y): side = 0
            For k = 0 To 4
                j = (k + 4) Mod 5
                setPoly3 ox(k), oy(k), ix(j), iy(j), ix(k), iy(k)
                e = sdPoly(X, Y)
                If e < d Then d = e
                ' which half of the point: left or right of its centre line
                If e < .5 Then
                    ds = (X - 10) * (oy(k) - 10.5) - (Y - 10.5) * (ox(k) - 10)
                    If ds > 0 Then side = 1
                End If
            Next
            pxBegin
            pxLayer _RGB32(150, 90, 10), cov(d)
            If side Then
                pxLayer _RGB32(240, 170, 30), cov(d + 1)
            Else
                pxLayer _RGB32(255, 222, 80), cov(d + 1)
            End If
            pxLayer _RGBA32(255, 255, 255, 230), cov(sdCircle(X, Y, 8, 7.5, 1.3))
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeStar& = img
End Function

' Soft round glow, strongest in the middle.
Function makeGlow& (c As _Unsigned Long)
    Dim img As Long, px As Long, py As Long, d As Single
    img = newSprite(48, 48)
    For py = 0 To 47
        For px = 0 To 47
            d = Sqr((px + .5 - 24) * (px + .5 - 24) + (py + .5 - 24) * (py + .5 - 24)) / 24
            If d < 1 Then
                pxBegin
                pxLayer c, (1 - d) * (1 - d) * .5
                pxEnd px, py
            End If
        Next
    Next
    _Dest 0
    makeGlow& = img
End Function

Function makeJetOrb&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(24, 24)
    For py = 0 To 23
        For px = 0 To 23
            X = px + .5: Y = py + .5
            pxBegin
            d = sdCircle(X, Y, 12, 12, 9.5)
            pxLayer _RGB32(96, 40, 18), cov(d)
            pxLayer sphereShade(_RGB32(255, 138, 48), X, Y, 12, 12, 9.5), cov(d + 1)
            d = sdBox(X, Y, 12, 11, 3.5, 4.5, 1.5)
            pxLayer _RGB32(40, 40, 58), cov(d)
            pxLayer mixColor(_RGB32(200, 202, 220), _RGB32(110, 112, 134), (X - 8.5) / 7), cov(d + 1)
            d = sdBox(X, Y, 12, 16.5, 2, 1.2, .5)
            pxLayer _RGB32(40, 40, 58), cov(d)
            pxLayer _RGB32(90, 92, 112), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeJetOrb& = img
End Function

' Crocodile head, two tiles long (CC in the level), snout to the left: only
' the jaws are above the water, the neck goes straight down, so what looks
' like something to stand on is exactly the solid part. The tiles are at
' x 2..51 of the image and their top (where the hero stands) at y 20; the
' 8 rows above the drawing coordinates leave room for the snout to open.
' The head (right tile, with the eye) never moves: it's a safe spot. The
' snout (left tile) opens at a hinge on the tile boundary.
' openAmt 0 = jaws shut, 1 = wide open.
Function makeCroc& (openAmt As Single)
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, d2 As Single
    Dim ux As Single, uy As Single, ang As Single, ca As Single, sa As Single, i As Long
    Dim ink As _Unsigned Long, grn As _Unsigned Long, lit As _Unsigned Long, belly As _Unsigned Long
    Dim tipX As Single, tipY As Single, top As Single
    Const HX = 28, HY = 21 ' snout hinge, where the snout meets the head
    ink = _RGB32(22, 50, 30): grn = _RGB32(68, 140, 64): lit = _RGB32(120, 184, 92): belly = _RGB32(178, 204, 120)
    ' (ux, uy) below maps a pixel into the upper snout's own frame, so a
    ' negative sa turns the drawn snout tip-up
    ang = .5 * openAmt
    ca = Cos(-ang): sa = Sin(-ang)
    ' where the upper snout's tip ends up, for the inside of the mouth
    tipX = HX + (4 - HX) * ca + (20.8 - HY) * sa
    tipY = HY - (4 - HX) * sa + (20.8 - HY) * ca
    img = newSprite(56, 60)
    For py = 0 To 59
        For px = 0 To 55
            X = px + .5: Y = py + .5 - 8
            ux = HX + (X - HX) * ca - (Y - HY) * sa
            uy = HY + (X - HX) * sa + (Y - HY) * ca
            pxBegin
            ' neck, going down into the water, in shadow under the head
            d = sdBox(X, Y, 40, 40, 9, 16, 6)
            pxLayer ink, cov(d): pxLayer mixColor(grn, _RGB32(30, 70, 40), (Y - 24) / 20), cov(d + 1.2)
            ' inside of the mouth, seen when open
            If openAmt > 0 Then
                setPoly3 HX + 1, HY, 4, 21.5, tipX, tipY
                d = sdPoly(X, Y)
                pxLayer _RGB32(120, 30, 50), cov(d): pxLayer _RGB32(222, 96, 110), cov(d + 1)
            End If
            ' lower jaw, the full length
            d = sdBox(X, Y, 27, 23.5, 24, 3.2, 2.8)
            pxLayer ink, cov(d): pxLayer belly, cov(d + 1.1)
            For i = 0 To 5 ' lower teeth
                setPoly3 5.5 + i * 4.3, 21, 8.5 + i * 4.3, 21, 7 + i * 4.3, 18.6 - openAmt
                pxLayer _RGB32(250, 250, 236), cov(sdPoly(X, Y))
            Next
            ' head (still) and upper snout (rotated) as one shape, so there's
            ' no seam between them while shut
            ' (each runs into the other, so neither's rounded end shows at the
            ' joint; past the hinge the snout dips down inside the head)
            d = sdBox(X, Y, 38, 16.6, 14, 4.8, 4)
            d2 = sdBox(ux, uy, 20, 16.6, 16, 4.8, 4)
            If d2 < d Then d = d2: top = uy Else top = Y
            pxLayer ink, cov(d): pxLayer mixColor(lit, grn, (top - 12) / 8), cov(d + 1.1)
            For i = 0 To 5 ' upper teeth
                setPoly3 4 + i * 4.3, 20.8, 7 + i * 4.3, 20.8, 5.5 + i * 4.3, 23.4
                pxLayer _RGB32(250, 250, 236), cov(sdPoly(ux, uy))
            Next
            For i = 0 To 2 ' scales along the top of the snout
                pxLayer _RGBA32(22, 50, 30, 90), cov(sdCircle(ux, uy, 12 + i * 6, 14, 1))
            Next
            pxLayer _RGBA32(22, 50, 30, 90), cov(sdCircle(X, Y, 32, 14, 1))
            d = sdCircle(ux, uy, 5, 12.8, 1.8) ' nostril bump
            pxLayer ink, cov(d): pxLayer lit, cov(d + 1)
            ' eye bump on the head
            d = sdCircle(X, Y, 42, 11.5, 3.8)
            pxLayer ink, cov(d): pxLayer _RGB32(242, 214, 80), cov(d + 1)
            pxLayer ink, cov(sdBox(X, Y, 42.5, 11.5, .7, 2.3, .5))
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeCroc& = img
End Function

' A leaf for the vines.
Function makeLeaf&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(12, 8)
    For py = 0 To 7
        For px = 0 To 11
            X = px + .5: Y = py + .5
            pxBegin
            d = sdFeather(X, Y, .5, 4, 0, 11, 3.3)
            pxLayer _RGB32(30, 76, 30), cov(d)
            pxLayer mixColor(_RGB32(120, 200, 80), _RGB32(56, 130, 48), Y / 8), cov(d + 1)
            pxLayer _RGBA32(30, 76, 30, 160), cov(Abs(Y - 4) - .4) * cov(d + 1.5)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeLeaf& = img
End Function

' The leafy branch a vine hangs from.
' The branch a vine hangs from: a bough coming down out of the canopy
' (above the top of the screen) to a knot at the anchor, with a cluster of
' leaves at the knot and more up where it meets the canopy. The anchor is
' at (BOUGH_X, BOUGH_Y) in the image.
Function makeClump&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, i As Long
    Dim t As Single, w As Single, cx As Single, cy As Single, ang As Single, nl As Long
    Dim lx(1 To 48) As Single, ly(1 To 48) As Single, la(1 To 48) As Single, ll(1 To 48) As Single
    Dim lc(1 To 48) As _Unsigned Long
    Dim ink As _Unsigned Long, bark As _Unsigned Long, barkLit As _Unsigned Long
    ink = _RGB32(20, 44, 24): bark = _RGB32(84, 58, 36): barkLit = _RGB32(132, 98, 62)
    nl = 48
    For i = 1 To nl
        If i <= 16 Then ' around the knot, leaving the anchor itself clear
            cx = BOUGH_X + 4: cy = BOUGH_Y - 10
            ang = (i / 16) * 6.283 + hash01(i, 61) * .5
            If Sin(ang) > .55 Then ang = ang + 1.6
            lx(i) = cx + Cos(ang) * 4: ly(i) = cy + Sin(ang) * 3
            ll(i) = 11 + hash01(i, 63) * 5
        ElseIf i <= 40 Then ' up where the bough meets the canopy, hanging down
            cy = 66 + hash01(i, 67) * 50
            lx(i) = boughX(cy) + (hash01(i, 65) - .5) * 44: ly(i) = cy
            ang = 1.57 + (hash01(i, 69) - .5) * 3.2
            ll(i) = 13 + hash01(i, 71) * 7
        Else ' pairs along the middle of the bough
            cy = 125 + (i - 41) * 7
            lx(i) = boughX(cy): ly(i) = cy
            If i Mod 2 Then ang = .5 + hash01(i, 69) * .5 Else ang = 2.6 - hash01(i, 69) * .5
            ll(i) = 10 + hash01(i, 71) * 4
        End If
        la(i) = ang
        lc(i) = mixColor(_RGB32(46, 110, 44), _RGB32(104, 178, 74), hash01(i, 73) * .6 + (i Mod 3) * .2)
    Next
    img = newSprite(110, 200)
    For py = 0 To 199
        For px = 0 To 109
            X = px + .5: Y = py + .5
            pxBegin
            ' the bough, tapering from the canopy down to the knot
            If Y <= BOUGH_Y + 2 Then
                cx = boughX(Y): w = 8 - 4 * Y / BOUGH_Y
                d = Abs(X - cx) - w
                If Y > BOUGH_Y - 2 Then d = sdCircle(X, Y, BOUGH_X, BOUGH_Y - 2, 4.5) ' the knot
                pxLayer ink, cov(d)
                pxLayer mixColor(barkLit, bark, (X - cx + w) / (2 * w)), cov(d + 1.2)
            End If
            For i = 1 To nl
                d = sdFeather(X, Y, lx(i), ly(i), la(i), ll(i), 3.6)
                If d < 2 Then
                    pxLayer ink, cov(d)
                    pxLayer lc(i), cov(d + 1)
                    ' midrib
                    pxLayer _RGBA32(30, 70, 34, 110), cov(Abs(sdFeather(X, Y, lx(i), ly(i), la(i), ll(i), .6)) - .1)
                End If
            Next
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeClump& = img
End Function

' Centre line of the vine branch at height y of its sprite: it leans in from
' the right and bends a little on the way down to the knot.
Function boughX! (y As Single)
    Dim t As Single
    t = y / BOUGH_Y
    If t < 0 Then t = 0
    If t > 1 Then t = 1
    boughX! = 80 + (BOUGH_X - 80) * t + Sin(t * 3.1416) * 10
End Function

' Teardrop flame, yellow at the top fading to orange.
Function makeFlame&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, d2 As Single
    img = newSprite(8, 13)
    For py = 0 To 12
        For px = 0 To 7
            X = px + .5: Y = py + .5
            pxBegin
            d = sdCircle(X, Y, 4, 4, 3.2)
            setPoly3 1, 4, 7, 4, 4, 12.5
            d2 = sdPoly(X, Y)
            If d2 < d Then d = d2
            pxLayer mixColor(_RGB32(255, 250, 200), _RGB32(255, 120, 30), Y / 12), cov(d) * .95
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeFlame& = img
End Function

Function makeWingsOrb&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(22, 22)
    For py = 0 To 21
        For px = 0 To 21
            X = px + .5: Y = py + .5
            pxBegin
            d = sdCircle(X, Y, 11, 11, 8.5)
            pxLayer _RGB32(20, 72, 36), cov(d)
            pxLayer sphereShade(_RGB32(92, 214, 116), X, Y, 11, 11, 8.5), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeWingsOrb& = img
End Function

' Three feathers fanning out from the orb; mirror = the right-hand wing.
Function makeWing& (mirror As Long)
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, i As Long
    Dim ang As Single, ln As Single, e As Single
    img = newSprite(18, 16)
    For py = 0 To 15
        For px = 0 To 17
            X = px + .5: Y = py + .5
            If mirror Then X = 18 - X
            d = 1000000000
            For i = 0 To 2
                ang = 3.1416 + (.55 - i * .45) ' pointing left, fanned out
                ln = 16.5 - i * 3
                e = sdFeather(X, Y, 17, 8, ang, ln, 2.3)
                If e < d Then d = e
            Next
            pxBegin
            pxLayer _RGB32(118, 128, 160), cov(d)
            pxLayer mixColor(_RGB32(255, 255, 255), _RGB32(200, 212, 236), (17 - X) / 17), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeWing& = img
End Function

' Rounded arrow pointing down at a little ground bar.
Function makeFootOrb&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(22, 26)
    For py = 0 To 25
        For px = 0 To 21
            X = px + .5: Y = py + .5
            pxBegin
            setPoly3 4.5, 5, 17.5, 5, 11, 15.5
            d = sdPoly(X, Y) - 1.8
            pxLayer _RGB32(40, 52, 88), cov(d)
            pxLayer mixColor(_RGB32(228, 240, 255), _RGB32(128, 178, 242), (Y - 3) / 14), cov(d + 1)
            pxLayer _RGBA32(255, 255, 255, 120), cov(sdBox(X, Y, 11, 5.2, 5.5, .6, .6))
            d = sdBox(X, Y, 11, 22, 8.5, 1.8, .9)
            pxLayer _RGB32(40, 52, 88), cov(d)
            pxLayer _RGB32(124, 146, 188), cov(d + 1)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeFootOrb& = img
End Function

Function makeSwitch& (onState As Long)
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(19, 19)
    For py = 0 To 18
        For px = 0 To 18
            X = px + .5: Y = py + .5
            pxBegin
            If onState Then
                d = sdBox(X, Y, 9.5, 9.5, 7.5, 7.5, 3)
                pxLayer _RGB32(112, 72, 12), cov(d)
                pxLayer mixColor(_RGB32(255, 234, 120), _RGB32(232, 162, 36), (Y - 2) / 15), cov(d + 1)
                d = sdCircle(X, Y, 9.5, 9.5, 3.5)
                pxLayer _RGB32(140, 92, 20), cov(d)
                pxLayer _RGB32(255, 250, 216), cov(d + 1)
            Else
                d = sdBox(X, Y, 9.5, 15, 7.5, 3, 1.5)
                pxLayer _RGB32(90, 60, 14), cov(d)
                pxLayer mixColor(_RGB32(186, 146, 70), _RGB32(140, 104, 44), (Y - 12) / 6), cov(d + 1)
            End If
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeSwitch& = img
End Function

' Bounce pad: a rubber cap with a highlight and an up arrow.
Function makePad&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(TILE, 13)
    For py = 0 To 12
        For px = 0 To TILE - 1
            X = px + .5: Y = py + .5
            pxBegin
            d = sdBox(X, Y, 12.5, 6, 12, 5.5, 4)
            pxLayer _RGB32(110, 20, 70), cov(d)
            pxLayer mixColor(_RGB32(255, 140, 200), _RGB32(214, 50, 130), (Y - 1) / 10), cov(d + 1.2)
            pxLayer _RGBA32(255, 255, 255, 150), cov(sdBox(X, Y, 12.5, 2.4, 8, .7, .7))
            setPoly3 8, 9, 17, 9, 12.5, 4.5
            pxLayer _RGB32(255, 245, 250), cov(sdPoly(X, Y))
            pxEnd px, py
        Next
    Next
    _Dest 0
    makePad& = img
End Function

' Fuel can: red jerrycan with a cap and a pale label band.
Function makeFuel&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    img = newSprite(16, 20)
    For py = 0 To 19
        For px = 0 To 15
            X = px + .5: Y = py + .5
            pxBegin
            d = sdBox(X, Y, 10, 3, 2.2, 2, .8) ' cap
            pxLayer _RGB32(50, 40, 40), cov(d)
            pxLayer _RGB32(170, 170, 186), cov(d + 1)
            d = sdBox(X, Y, 8, 11.5, 6.5, 7.5, 2.2) ' body
            pxLayer _RGB32(80, 20, 18), cov(d)
            pxLayer mixColor(_RGB32(255, 104, 80), _RGB32(196, 40, 32), (X - 2) / 12), cov(d + 1)
            pxLayer _RGBA32(255, 236, 200, 220), cov(sdBox(X, Y, 8, 12, 4.5, 2, .8))
            pxLayer _RGBA32(255, 255, 255, 120), cov(sdBox(X, Y, 3.6, 10, .7, 4, .5))
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeFuel& = img
End Function

' Barrier block: rounded, with soft yellow and dark hazard stripes.
Function makeBarrier&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single, v As Single
    img = newSprite(21, TILE)
    For py = 0 To TILE - 1
        For px = 0 To 20
            X = px + .5: Y = py + .5
            pxBegin
            d = sdBox(X, Y, 10.5, 12.5, 10, 12, 2.5)
            pxLayer _RGB32(100, 66, 12), cov(d)
            pxLayer mixColor(_RGB32(255, 222, 96), _RGB32(232, 160, 34), Y / TILE), cov(d + 1)
            v = Sin((X + Y) * 3.1416 / 5) * 3 + .5 ' stripes with soft edges
            If v > 1 Then v = 1
            If v > 0 Then pxLayer _RGBA32(70, 52, 24, 170), v * cov(d + 3)
            pxLayer _RGBA32(255, 255, 230, 140), cov(Abs(d + 2) - .5) * cov(Y - 12)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makeBarrier& = img
End Function

' Upright ring, lit on its upper left.
Function makePortal&
    Dim img As Long, px As Long, py As Long, X As Single, Y As Single, d As Single
    Dim qx As Single, qy As Single, e As Single, h As Single
    img = newSprite(22, 32)
    For py = 0 To 31
        For px = 0 To 21
            X = px + .5: Y = py + .5
            qx = (X - 11) / 8: qy = (Y - 16) / 13
            e = (Sqr(qx * qx + qy * qy) - 1) * 9
            d = Abs(e) - 1.8
            h = .5 + .5 * Cos(_Atan2(Y - 16, X - 11) + 2.4)
            pxBegin
            pxLayer _RGBA32(230, 170, 255, 60), cov(e)
            pxLayer _RGB32(84, 26, 140), cov(d)
            pxLayer mixColor(_RGB32(150, 70, 232), _RGB32(255, 214, 255), h), cov(d + .9)
            pxEnd px, py
        Next
    Next
    _Dest 0
    makePortal& = img
End Function

Function fuelBarScale! (f As Long)
    If f > JET_FUEL Then fuelBarScale! = f / JET_FUEL Else fuelBarScale! = 1
End Function

'--- particles

Sub spawnParticle (x As Single, y As Single, xv As Single, yv As Single, life As Single, size As Single, c As _Unsigned Long)
    Dim i As Long
    For i = 1 To UBound(particles)
        If particles(i).life <= 0 Then
            particles(i).x = x: particles(i).y = y
            particles(i).xv = xv: particles(i).yv = yv
            particles(i).life = life: particles(i).maxLife = life
            particles(i).size = size: particles(i).c = c
            Exit Sub
        End If
    Next
End Sub

Sub burst (x As Single, y As Single, n As Long, c As _Unsigned Long)
    Dim i As Long, a As Single, s As Single
    For i = 1 To n
        a = Rnd * 6.283: s = 1 + Rnd * 5
        spawnParticle x, y, Cos(a) * s, Sin(a) * s - 2, 30 + Rnd * 30, 2 + Rnd * 3, c
    Next
End Sub

Sub dust (x As Single, y As Single, n As Long)
    Dim i As Long
    For i = 1 To n
        spawnParticle x + (Rnd - .5) * 10, y - 2, (Rnd - .7) * 2, -Rnd * 1.2, 15 + Rnd * 10, 2 + Rnd * 2, _RGBA32(255, 255, 255, 180)
    Next
End Sub

Sub ring (x As Single, y As Single, c As _Unsigned Long)
    Dim i As Long, a As Single
    For i = 0 To 11
        a = i * 6.283 / 12
        spawnParticle x, y, Cos(a) * 3, Sin(a) * 3, 20, 3, c
    Next
End Sub

Sub updateParticles
    Dim i As Long
    For i = 1 To UBound(particles)
        If particles(i).life > 0 Then
            particles(i).x = particles(i).x + particles(i).xv
            particles(i).y = particles(i).y + particles(i).yv
            particles(i).yv = particles(i).yv + .15
            particles(i).xv = particles(i).xv * .97
            particles(i).life = particles(i).life - 1
        End If
    Next
End Sub

Sub drawParticles (cx As Long, oy As Long)
    Dim i As Long, s As Single, a As Single, c As _Unsigned Long
    For i = 1 To UBound(particles)
        If particles(i).life > 0 Then
            a = particles(i).life / particles(i).maxLife
            c = particles(i).c
            s = particles(i).size
            Line (particles(i).x - cx - s / 2, particles(i).y + oy - s / 2)-Step(s, s), _RGBA32(_Red32(c), _Green32(c), _Blue32(c), _Alpha32(c) * a), BF
        End If
    Next
End Sub

'--- text and screens

' Large text: each string is drawn small with every pixel fully on or off
' (browser fonts have soft edges that turn into grey blocks when scaled up),
' cached, then scaled. Fading text reuses a few alpha steps.
Sub bigText (s As String, cx As Single, cy As Single, scale As Single, c As _Unsigned Long)
    Dim x As Single, y As Single, w As Long, h As Long, a As Long, img As Long
    If Len(s) = 0 Then Exit Sub
    w = _PrintWidth(s): h = _FontHeight
    x = cx - w * scale / 2: y = cy - h * scale / 2
    a = _Alpha32(c)
    If a >= 224 Then a = 255 Else a = (a \ 32) * 32
    If a = 0 Then Exit Sub
    img = crispText(s, _RGBA32(30, 26, 46, a))
    _PutImage (x + scale, y + scale)-(x + scale + w * scale - 1, y + scale + h * scale - 1), img
    img = crispText(s, _RGBA32(_Red32(c), _Green32(c), _Blue32(c), a))
    _PutImage (x, y)-(x + w * scale - 1, y + h * scale - 1), img
End Sub

' The text is drawn from the glyph shapes as runs of pixels: reading pixels
' back (Point, and PSet in QBJS) stalls a browser's GPU, which dropped frames
' while the countdown's tenths were changing.
Function crispText& (s As String, c As _Unsigned Long)
    Dim i As Long, k As String, img As Long, ch As Long, x As Long, y As Long, x0 As Long
    k = s + "|" + Hex$(c)
    For i = 1 To TEXT_CACHE
        If textKey(i) = k Then crispText& = textImg(i): Exit Function
    Next
    If Not glyphsRead Then readGlyphs
    img = _NewImage(Len(s) * 8, 16, 32)
    _Dest img
    For i = 1 To Len(s)
        ch = Asc(s, i)
        If ch > 32 And ch <= 126 Then
            For y = 0 To 15
                x0 = -1 ' start of the current run of pixels
                For x = 0 To 7
                    If glyphOn(ch, x, y) Then
                        If x0 < 0 Then x0 = x
                        If x = 7 Then Line ((i - 1) * 8 + x0, y)-((i - 1) * 8 + x, y), c, BF
                    ElseIf x0 >= 0 Then
                        Line ((i - 1) * 8 + x0, y)-((i - 1) * 8 + x - 1, y), c, BF
                        x0 = -1
                    End If
                Next
            Next
        End If
    Next
    _Dest 0
    textNext = textNext Mod TEXT_CACHE + 1
    If textImg(textNext) <> 0 Then _FreeImage textImg(textNext)
    textImg(textNext) = img: textKey(textNext) = k
    crispText& = img
End Function

' Read the shape of every character from the (8x16) font, in one go. Done
' again for each level, in case a browser's font was still loading.
Sub readGlyphs
    Dim img As Long, ch As Long, x As Long, y As Long
    img = _NewImage(95 * 8, 16, 32)
    _Dest img
    _PrintMode _KeepBackground
    ' black, as Safari fattens the soft edges of light text enough to pass for
    ' solid below (only the alpha is used)
    Color _RGB32(0, 0, 0)
    For ch = 32 To 126
        _PrintString ((ch - 32) * 8, 0), Chr$(ch)
    Next
    _Source img
    For ch = 32 To 126
        For y = 0 To 15
            For x = 0 To 7
                glyphOn(ch, x, y) = (_Alpha32(Point((ch - 32) * 8 + x, y)) >= 128)
            Next
        Next
    Next
    _Source 0
    _Dest 0
    _FreeImage img
    For x = 1 To TEXT_CACHE: textKey(x) = "": Next
    glyphsRead = TRUE
End Sub

Sub textAt (s As String, x As Single, y As Single, c As _Unsigned Long)
    _PrintMode _KeepBackground
    Color _RGBA32(0, 0, 0, 120)
    _PrintString (x + 1, y + 1), s
    Color c
    _PrintString (x, y), s
End Sub

Sub centerText (s As String, y As Single, c As _Unsigned Long)
    textAt s, SW / 2 - _PrintWidth(s) / 2, y, c
End Sub

Sub dimScreen (a As Long)
    Line (0, 0)-(SW - 1, SH - 1), _RGBA32(10, 10, 30, a), BF
End Sub

Function levelLabel$ (n As Long)
    levelLabel$ = "Level" + Str$(n) + " - " + levelName
End Function

Sub drawHud
    Dim bx As Single, bw As Single, p As Single, s As String

    textAt levelLabel(levelNum), 10, 8, _RGB32(255, 255, 255)
    s = "Deaths:" + Str$(levelDeaths)
    textAt s, SW - 10 - _PrintWidth(s), 8, _RGB32(255, 255, 255)

    ' progress bar with the best attempt marked
    bw = 240: bx = SW / 2 - bw / 2
    Line (bx - 2, 10)-Step(bw + 3, 11), _RGBA32(0, 0, 0, 90), BF
    p = progressPct / 100
    Line (bx, 12)-Step(bw * p, 7), _RGB32(255, 255, 255), BF
    If bestPct(levelNum) > 0 Then
        Line (bx + bw * bestPct(levelNum) / 100, 9)-Step(1, 13), _RGB32(255, 210, 60), BF
    End If
    If muted Then textAt "muted", SW - 10 - _PrintWidth("muted"), 26, _RGB32(255, 255, 255)
    If freeMove Then
        textAt "Score:" + Str$(score) + "   Stars:" + Str$(starsGot) + " /" + Str$(nStars), 10, 26, _RGB32(255, 225, 110)
        drawCountdown
    End If
End Sub

' Free-move countdown, under the progress bar: m:ss, with tenths and in red
' for the last ten seconds (pulsing on each second).
Sub drawCountdown
    Dim s As String, t As Long, c As _Unsigned Long, sc As Single
    t = timeLeft
    If t > 10 * 60 Then
        s = timeText(t + 59) ' round up, so it reads 0:10 until it goes red
        c = _RGB32(255, 255, 255): sc = 2
    Else
        s = LTrim$(Str$(t \ 60)) + "." + LTrim$(Str$((t Mod 60) \ 6))
        c = _RGB32(255, 90, 80): sc = 2 + (t Mod 60) / 60
        If gameState <> ST_PLAY Then sc = 2
    End If
    bigText s, SW / 2, 40, sc, c
End Sub

' ticks as m:ss
Function timeText$ (t As Long)
    Dim sec As Long
    sec = t \ 60
    timeText$ = LTrim$(Str$(sec \ 60)) + ":" + Right$("0" + LTrim$(Str$(sec Mod 60)), 2)
End Function

Sub drawTitle
    dimScreen 90
    bigText "LEAP LINE", SW / 2, 110, 6, _RGB32(255, 255, 255)
    centerText "Tap to hop, hold to jump higher. Don't stop, don't fall.", 175, _RGB32(255, 255, 255)
    centerText "<  " + levelLabel(titleLevel) + "  >", 250, _RGB32(255, 230, 120)
    If freeMove And bestScore(titleLevel) > 0 Then
        centerText "best score:" + Str$(bestScore(titleLevel)), 272, _RGB32(255, 225, 110)
    ElseIf bestPct(titleLevel) > 0 Then
        centerText "best:" + Str$(bestPct(titleLevel)) + "%", 272, _RGB32(255, 255, 255)
    End If
    If levelCount > 1 Then centerText "levels played:" + Str$(playedCount) + " of" + Str$(levelCount), 292, _RGBA32(255, 255, 255, 160)
    If (frameCount \ 30) Mod 2 = 0 Then centerText "SPACE / click / tap to play", 320, _RGB32(255, 255, 255)
    If freeMove Then
        centerText "F free move: ON  (arrows / A D walk, SPACE jump, up / W enter portals)", 360, _RGB32(150, 250, 170)
        centerText "Beat the clock and grab the stars: chain them for a combo", 378, _RGB32(255, 225, 110)
    Else
        centerText "F free move: off", 360, _RGBA32(255, 255, 255, 150)
    End If
    centerText "R restart   M mute   ESC menu", SH - 30, _RGBA32(255, 255, 255, 180)
End Sub

Sub drawDeadScreen
    Dim s As String
    dimScreen 110
    bigText LTrim$(Str$(lastPct)) + "%", SW / 2, 150, 7, _RGB32(255, 255, 255)
    Select Case deathCause
        Case DIE_CRASH: s = "Bonk! Hit a wall."
        Case DIE_SPIKE: s = "Ouch! Spikes."
        Case DIE_LAVA
            If th.jungle Then s = "Stuck in the tar!" Else s = "Too hot!"
        Case DIE_CROC: s = "Chomp! Wait for the jaws to shut, or stand on the head."
        Case DIE_TIME: s = "Time's up!"
        Case DIE_WATER
            If th.hotSea Then s = "Too hot!" Else s = "Splash!"
            If th.disco Then s = "Fell off the dance floor!"
    End Select
    centerText s, 225, _RGB32(255, 230, 120)
    If freeMove Then
        centerText "score:" + Str$(score) + "   best:" + Str$(bestScore(levelNum)) + "   attempt" + Str$(attempt), 255, _RGB32(255, 255, 255)
    Else
        centerText "best:" + Str$(bestPct(levelNum)) + "%    attempt" + Str$(attempt), 255, _RGB32(255, 255, 255)
    End If
    If stateTicks > 15 Then centerText "SPACE / click to retry", 300, _RGB32(255, 255, 255)
End Sub

Sub drawWonScreen
    Dim s As String
    dimScreen 90
    bigText "COMPLETE!", SW / 2, 140, 5, _RGB32(255, 230, 90)
    centerText "Deaths on this level:" + Str$(levelDeaths), 210, _RGB32(255, 255, 255)
    If freeMove Then
        s = "Stars:" + Str$(starsGot) + " /" + Str$(nStars) + "   time bonus: +" + LTrim$(Str$(timeBonus))
        If allBonus > 0 Then s = s + "   all stars: +" + LTrim$(Str$(allBonus))
        centerText s, 232, _RGB32(255, 255, 255)
        If newBest Then
            centerText "Score:" + Str$(score) + "   NEW BEST!", 250, _RGB32(255, 225, 110)
        Else
            centerText "Score:" + Str$(score) + "   best:" + Str$(bestScore(levelNum)), 250, _RGB32(255, 225, 110)
        End If
    End If
    If stateTicks > 40 Then
        If levelNum < levelCount Then
            centerText "SPACE / click for level" + Str$(levelNum + 1), 280, _RGB32(255, 255, 255)
        Else
            centerText "SPACE / click to finish", 280, _RGB32(255, 255, 255)
        End If
    End If
End Sub

Sub drawEndScreen
    dimScreen 140
    bigText "ALL CLEAR", SW / 2, 140, 6, _RGB32(255, 230, 90)
    centerText "Total deaths:" + Str$(deathsTotal), 220, _RGB32(255, 255, 255)
    If stateTicks > 40 Then centerText "SPACE / click for the title screen", 270, _RGB32(255, 255, 255)
End Sub

'--- sound: soft WAV effects, loaded the same way in QB64-PE and QBJS.
' A missing file just means that effect stays silent.

Sub loadSounds
    Dim names(1 To 21) As String, i As Long, folder As String
    names(1) = "jump": names(2) = "airjump": names(3) = "flap"
    names(4) = "gem": names(5) = "switch": names(6) = "teleport"
    names(7) = "mode": names(8) = "die": names(9) = "win"
    names(10) = "arrive"
    For i = 1 To 8: names(SFX_STAR + i - 1) = "star" + LTrim$(Str$(i)): Next
    names(SFX_VINE) = "vine"
    names(SFX_BOUNCE) = "bounce": names(SFX_BIGBOUNCE) = "bigbounce"
    For i = 1 To 21
$If WEB Then
$Else
        makeSoundIfMissing names(i)
$End If
        sounds(i) = _SndOpen(sfxPath(names(i)))
        loadTick
    Next
    For i = 0 To 4
$If WEB Then
$Else
        makeMusicIfMissing i
$End If
        music(i) = _SndOpen(sfxPath("music" + LTrim$(Str$(i))))
        loadTick
    Next
    If ALT_DISCO Then folder = "alt/" Else folder = ""
    For i = DISCO To LAST_THEME ' a whole song and two cuts of it, too long to make at startup
        music(i) = _SndOpen(sfxPath(folder + "music" + LTrim$(Str$(i)) + ".mp3"))
        loadTick
    Next
$If WEB Then
$Else
    makeVictoryIfMissing
$End If
    victorySong = _SndOpen(sfxPath("victory"))
    loadTick
End Sub

' The current level's theme tune loops while you play (and on the title
' screen, for the level picked there). Starting the level from the title,
' or dying, stops it, so the attempt starts it over from the top (_SndStop
' rewinds). Winning swaps it for the
' victory song, which plays once and is cut short if you move on before it
' ends. M mutes it all along with everything else.
' The disco levels are laid out to their song, so there the song also starts over
' when R restarts the attempt, and muting only turns it down: either way it
' stays in step with the level.
Sub updateMusic
    Static playing As Long ' theme + 1 of the tune playing, 0 = none
    Static cheering As Long ' the victory song is playing
    Static onTitle As Long ' the title screen was showing last time
    Static hushed As Long ' the disco song is turned down
    Dim want As Long, won As Long, i As Long
    If ((onTitle And gameState <> ST_TITLE) Or tuneRestart) And playing > 0 Then
        _SndStop music(playing - 1) ' left the title: the level starts the tune afresh
        playing = 0
    End If
    tuneRestart = FALSE
    onTitle = (gameState = ST_TITLE)
    won = (gameState = ST_WON Or gameState = ST_END) And Not muted And Not headless And victorySong > 0
    If won <> cheering Then
        If won Then _SndPlay victorySong Else _SndStop victorySong
        cheering = won
    End If
    want = 0
    If (Not muted Or levelTheme >= DISCO) And Not headless And gameState <> ST_END And gameState <> ST_DEAD And gameState <> ST_WON Then
        If music(levelTheme) > 0 Then want = levelTheme + 1
    End If
$If WEB Then
    ' browsers only start sound after a click or key, so wait for the first level
    If gameState = ST_TITLE And playing = 0 Then want = 0
$End If
    If muted <> hushed Then
        For i = DISCO To LAST_THEME
            If music(i) > 0 Then
                If muted Then _SndVol music(i), 0 Else _SndVol music(i), 1
            End If
        Next
        hushed = muted
    End If
    If want = playing Then Exit Sub
    If playing > 0 Then _SndStop music(playing - 1)
    If want > 0 Then _SndLoop music(want - 1)
    playing = want
End Sub

$If WEB Then
$Else
'--- native only (QBJS still compiles these subs but never calls them, as
' it can't write files): the sounds are generated here, so a native build doesn't
' need sfx/ shipped with it; any missing WAV is written on startup. To change
' a sound, edit its numbers below, delete its file and run the game. (QBJS
' loads the committed WAVs instead, see sfxPath.)
'
' Each sound is a sum of soft sine "voices": a pitch glide with a smooth
' attack and an exponential fade, kept quiet (peaks well below full scale).
Sub makeSoundIfMissing (n As String)
    Dim buf(0) As Single, f As String, f1 As Single
    f = "sfx/" + n + ".wav"
    If _FileExists(f) Then Exit Sub
    If Not _DirExists("sfx") Then MkDir "sfx"
    ' voices: start Hz, end Hz, delay s, length s, volume
    Select Case n
        Case "jump"
            sndNew buf(), .12: sndVoice buf(), 330, 560, 0, .1, .22: sndVoice buf(), 660, 1120, 0, .06, .05
        Case "airjump"
            sndNew buf(), .14: sndVoice buf(), 520, 860, 0, .12, .18: sndVoice buf(), 1040, 1720, .01, .08, .05
        Case "flap"
            sndNew buf(), .08: sndVoice buf(), 230, 320, 0, .07, .14
        Case "gem"
            sndNew buf(), .3: sndVoice buf(), 1318, 1318, 0, .22, .12: sndVoice buf(), 1760, 1760, .06, .24, .1
        Case "switch"
            sndNew buf(), .2: sndVoice buf(), 440, 440, 0, .09, .14: sndVoice buf(), 660, 660, .08, .12, .14
        Case "teleport"
            sndNew buf(), .3: sndVoice buf(), 300, 1200, 0, .28, .12: sndVoice buf(), 450, 1800, .02, .24, .04
        Case "arrive"
            sndNew buf(), .3: sndVoice buf(), 1200, 300, 0, .26, .1: sndVoice buf(), 1800, 450, .02, .22, .03
        Case "mode"
            sndNew buf(), .25: sndVoice buf(), 660, 660, 0, .08, .1: sndVoice buf(), 880, 880, .06, .08, .1: sndVoice buf(), 1100, 1100, .12, .12, .1
        Case "die"
            sndNew buf(), .4: sndVoice buf(), 420, 110, 0, .36, .24: sndVoice buf(), 210, 70, .02, .34, .1
        Case "star1", "star2", "star3", "star4", "star5", "star6", "star7", "star8"
            ' a bell going up the major pentatonic scale, one step per combo
            f1 = Val(Mid$("10471175131915681760209323492637", (Val(Right$(n, 1)) - 1) * 4 + 1, 4))
            sndNew buf(), .3: sndVoice buf(), f1, f1, 0, .25, .1: sndVoice buf(), f1 * 2, f1 * 2, 0, .12, .03
            sndVoice buf(), f1 * 1.5, f1 * 1.5, .04, .2, .04
        Case "vine"
            ' a quick Arabic-sounding yell: A > E... > G < D > E, slurred
            sndNew buf(), .87: sndSlur buf(), "A4:.06 E5:.32 G5:.07 D5:.07 E5:.25", .13
        Case "bounce"
            sndNew buf(), .22: sndVoice buf(), 180, 620, 0, .2, .24: sndVoice buf(), 360, 1240, .02, .12, .05
        Case "bigbounce"
            sndNew buf(), .32: sndVoice buf(), 180, 930, 0, .3, .24: sndVoice buf(), 360, 1860, .02, .2, .06
        Case "win"
            sndNew buf(), .7: sndVoice buf(), 523, 523, 0, .25, .14: sndVoice buf(), 659, 659, .1, .25, .14
            sndVoice buf(), 784, 784, .2, .25, .14: sndVoice buf(), 1046, 1046, .3, .38, .14
        Case Else
            Exit Sub
    End Select
    sndSaveWav buf(), f
End Sub

' Theme tunes: a melody over a chord per bar, from which a bass line and an
' arpeggio are made with a per-theme rhythm, plus soft drums. Eight bars of
' eighth notes that loop seamlessly (note tails wrap round to the start).
'   melody: note:eighths, e.g. "F#5:2" (b for flat, R for a rest)
'   chords: one per bar, e.g. "Am", "Eb"
'   patterns, one char per eighth (- holds): bass R root, F fifth, O octave;
'   arpeggio 0 1 2 = chord tones; drums K kick, H hat, B both
Sub makeMusicIfMissing (n As Long)
    Dim buf(0) As Single, f As String, bpm As Single, chords As String, mel As String
    Dim bassPat As String, arpPat As String, drumPat As String, lead As Long, leadVol As Single
    Dim e8 As Long, total As Long, bar As Long, st As Long, ch As String, d As Long, k As Long
    Dim root As Long, minor As Long, tok As String, nt As Long, at8 As Long, q As Long
    Dim i As Long, peak As Single
    f = "sfx/music" + LTrim$(Str$(n)) + ".wav"
    If _FileExists(f) Then Exit Sub
    If Not _DirExists("sfx") Then MkDir "sfx"
    Select Case n
        Case 0 ' meadow: bright and bouncy
            bpm = 132: lead = 1: leadVol = .26
            chords = "C G Am F C F Dm G"
            mel = "E5:2 G5:2 C6:2 G5:2 D5:2 G5:2 B5:3 A5:1 C6:2 B5:1 A5:1 E5:4 F5:2 A5:2 G5:2 F5:2 "
            mel = mel + "E5:2 G5:2 C6:3 D6:1 C6:2 A5:2 F5:4 D5:2 F5:2 A5:2 C6:2 B5:4 G5:2 R:2"
            bassPat = "R-F-O-F-": arpPat = "0121-121": drumPat = "K-H-K-H-"
        Case 1 ' dusk: mellow, minor
            bpm = 104: lead = 1: leadVol = .24
            chords = "Am F C G Am F Dm E"
            mel = "A4:3 C5:1 E5:4 F5:2 E5:2 C5:4 E5:3 D5:1 C5:2 G4:2 B4:2 D5:2 G4:4 "
            mel = mel + "A4:2 E5:2 A5:3 G5:1 F5:3 E5:1 C5:4 D5:2 F5:2 A5:2 F5:2 G#5:4 E5:2 B4:2"
            bassPat = "R---F---": arpPat = "0-1-2-1-": drumPat = "K-H---H-"
        Case 2 ' desert: plucked, a little exotic
            bpm = 120: lead = 3: leadVol = .3
            chords = "D Eb D Cm D Eb Cm D"
            mel = "D5:1 Eb5:1 F#5:2 A5:2 F#5:2 G5:2 F#5:1 Eb5:1 D5:4 A4:2 D5:2 F#5:2 A5:2 G5:3 Eb5:1 C5:4 "
            mel = mel + "D5:1 Eb5:1 F#5:2 G5:2 A5:2 Bb5:2 A5:1 G5:1 F#5:2 Eb5:2 G5:2 Eb5:2 C5:2 Eb5:2 D5:6 R:2"
            bassPat = "R--R--F-": arpPat = "--------": drumPat = "K--K--H-"
        Case 3 ' night: slow bells
            bpm = 92: lead = 4: leadVol = .22
            chords = "Em C G D Em C Am B"
            mel = "B4:4 E5:4 G5:6 E5:2 D5:4 B4:4 A4:6 R:2 B4:2 E5:2 G5:2 B5:2 C6:4 G5:4 A5:3 G5:1 E5:4 D#5:6 R:2"
            bassPat = "R-------": arpPat = "0-2-1-2-": drumPat = "--------"
        Case 4 ' jungle: marimba and drums
            bpm = 116: lead = 5: leadVol = .3
            chords = "Am G Am G F G Am E"
            mel = "A4:1 C5:1 R:1 E5:1 D5:1 C5:1 A4:2 G4:1 B4:1 R:1 D5:1 E5:2 D5:2 A4:1 C5:1 R:1 E5:1 G5:1 E5:1 D5:2 "
            mel = mel + "D5:1 E5:1 D5:1 B4:1 G4:4 A4:1 C5:1 F5:2 E5:1 C5:1 A4:2 B4:1 D5:1 G5:2 E5:1 D5:1 B4:2 "
            mel = mel + "C5:1 E5:1 A5:2 G5:1 E5:1 D5:1 C5:1 B4:2 G#4:2 E4:2 R:2"
            bassPat = "R--RF-R-": arpPat = "--------": drumPat = "K-HK-HH-"
        Case Else
            Exit Sub
    End Select

    e8 = Int(60 / bpm / 2 * SND_RATE) ' samples per eighth
    total = 64 * e8
    ReDim buf(0 To total - 1) As Single

    For bar = 0 To 7
        tok = wordOf(chords, bar)
        root = noteSemi(tok): minor = (Right$(tok, 1) = "m")
        For st = 0 To 7
            at8 = (bar * 8 + st) * e8
            ' how long until the next step in this bar that isn't "-"
            d = 1
            Do While st + d < 8
                If Mid$(bassPat, st + d + 1, 1) <> "-" Then Exit Do
                d = d + 1
            Loop
            ch = Mid$(bassPat, st + 1, 1)
            k = 36 + root
            If ch = "F" Then k = k + 7
            If ch = "O" Then k = k + 12
            If ch <> "-" Then musNote buf(), at8, k, d * e8, .3, 2
            ch = Mid$(arpPat, st + 1, 1)
            If ch <> "-" Then
                d = 1
                Do While st + d < 8
                    If Mid$(arpPat, st + d + 1, 1) <> "-" Then Exit Do
                    d = d + 1
                Loop
                k = 60 + root
                If ch = "1" Then k = k + 4 + minor ' minor is -1 when true
                If ch = "2" Then k = k + 7
                musNote buf(), at8, k, d * e8, .11, 3
            End If
            ch = Mid$(drumPat, st + 1, 1)
            If ch = "K" Or ch = "B" Then musNote buf(), at8, 0, e8, .32, 6
            If ch = "H" Or ch = "B" Then musNote buf(), at8, 0, e8, .05, 7
        Next
    Next

    at8 = 0: i = 0
    Do
        tok = wordOf(mel, i)
        If tok = "" Then Exit Do
        q = InStr(tok, ":")
        d = Val(Mid$(tok, q + 1))
        If Left$(tok, 1) <> "R" Then
            nt = noteSemi(Left$(tok, q - 1)) + 12 * (Val(Mid$(tok, q - 1, 1)) + 1)
            musNote buf(), at8 * e8, nt, d * e8, leadVol, lead
        End If
        at8 = at8 + d: i = i + 1
    Loop

    ' quieter than the sound effects
    For i = 0 To total - 1
        If Abs(buf(i)) > peak Then peak = Abs(buf(i))
    Next
    If peak > 0 Then
        For i = 0 To total - 1: buf(i) = buf(i) * .17 / peak: Next
    End If
    sndSaveWav buf(), f
End Sub

' The victory song: a short fanfare over C - F G - C, in the theme tunes'
' instruments, ending on a ringing chord. Not a loop, so the buffer runs on
' past the last note to let it fade.
Sub makeVictoryIfMissing
    Dim buf(0) As Single, f As String, e8 As Long, mel As String, tok As String
    Dim i As Long, q As Long, d As Long, at8 As Long, nt As Long, peak As Single
    f = "sfx/victory.wav"
    If _FileExists(f) Then Exit Sub
    If Not _DirExists("sfx") Then MkDir "sfx"
    e8 = Int(60 / 150 / 2 * SND_RATE) ' 150 bpm
    ReDim buf(0 To 30 * e8 - 1) As Single

    ' melody, soft lead doubled an octave up by a quiet bell
    mel = "G4:1 C5:1 E5:1 G5:3 E5:1 G5:1 A5:2 F5:1 A5:1 G5:2 D5:1 B4:1 C6:8"
    Do
        tok = wordOf(mel, i)
        If tok = "" Then Exit Do
        q = InStr(tok, ":")
        d = Val(Mid$(tok, q + 1))
        nt = noteSemi(Left$(tok, q - 1)) + 12 * (Val(Mid$(tok, q - 1, 1)) + 1)
        musNote buf(), at8 * e8, nt, d * e8, .28, 1
        musNote buf(), at8 * e8, nt + 12, d * e8, .05, 4
        at8 = at8 + d: i = i + 1
    Loop

    ' bass: C, then F and G, then a long low C
    musNote buf(), 0, 36, 3 * e8, .32, 2: musNote buf(), 3 * e8, 43, 3 * e8, .28, 2
    musNote buf(), 6 * e8, 36, 2 * e8, .3, 2
    musNote buf(), 8 * e8, 41, 4 * e8, .32, 2: musNote buf(), 12 * e8, 43, 4 * e8, .32, 2
    musNote buf(), 16 * e8, 36, 8 * e8, .36, 2
    ' plucked chord stabs, then the final chord on bells
    musNote buf(), 3 * e8, 64, e8, .1, 3: musNote buf(), 3 * e8, 67, e8, .1, 3
    musNote buf(), 10 * e8, 65, e8, .1, 3: musNote buf(), 10 * e8, 69, e8, .1, 3
    musNote buf(), 14 * e8, 62, e8, .1, 3: musNote buf(), 14 * e8, 67, e8, .1, 3
    musNote buf(), 16 * e8, 60, 0, .12, 4: musNote buf(), 16 * e8, 64, 0, .12, 4
    musNote buf(), 16 * e8, 67, 0, .12, 4
    ' drums: kick on the beats, a pickup roll into the last chord
    For i = 0 To 14 Step 2: musNote buf(), i * e8, 0, e8, .3, 6: Next
    musNote buf(), 15 * e8, 0, e8, .22, 6
    musNote buf(), 16 * e8, 0, e8, .4, 6: musNote buf(), 16 * e8, 0, e8, .08, 7

    ' a touch louder than the theme tunes, as it plays on its own
    For i = 0 To UBound(buf)
        If Abs(buf(i)) > peak Then peak = Abs(buf(i))
    Next
    If peak > 0 Then
        For i = 0 To UBound(buf): buf(i) = buf(i) * .22 / peak: Next
    End If
    sndSaveWav buf(), f
End Sub

' Word i (from 0) of a space-separated list, "" past the end.
Function wordOf$ (s As String, i As Long)
    Dim a As Long, b As Long, n As Long
    a = 1
    For n = 1 To i
        a = InStr(a, s, " ")
        If a = 0 Then Exit Function
        a = a + 1
    Next
    b = InStr(a, s, " ")
    If b = 0 Then b = Len(s) + 1
    wordOf$ = Mid$(s, a, b - a)
End Function

' Semitone of a note or chord name above C: "C" 0, "F#" 6, "Bb" 10.
Function noteSemi& (s As String)
    Dim k As Long
    k = InStr("C D EF G A B", Left$(s, 1)) - 1
    If Mid$(s, 2, 1) = "#" Then k = k + 1
    If Mid$(s, 2, 1) = "b" Then k = k - 1
    noteSemi& = (k + 12) Mod 12
End Function

' One note into a looping buffer, starting at sample st and held for dur
' samples (plucked sounds ring on regardless). k is a MIDI note number.
' Instruments: 1 soft lead (a few harmonics, slight vibrato), 2 round bass,
' 3 pluck, 4 bell, 5 marimba, 6 kick, 7 hat (filtered noise).
Sub musNote (buf() As Single, st As Long, k As Long, dur As Long, vol As Single, inst As Long)
    Dim i As Long, n As Long, total As Long, t As Single, env As Single, v As Single
    Dim hz As Single, ph As Double, f As Single, rel As Long, nz As Single, prev As Single
    total = UBound(buf) + 1
    hz = 440 * 2 ^ ((k - 69) / 12)
    rel = Int(.08 * SND_RATE)
    Select Case inst
        Case 1, 2: n = dur + rel
        Case 3: n = Int(.5 * SND_RATE)
        Case 4: n = Int(1.6 * SND_RATE)
        Case 5: n = Int(.6 * SND_RATE)
        Case 6: n = Int(.16 * SND_RATE)
        Case 7: n = Int(.05 * SND_RATE)
    End Select
    For i = 0 To n - 1
        t = i / SND_RATE
        Select Case inst
            Case 1
                f = hz * (1 + .004 * Sin(t * 31) * maxf(0, t - .15))
                ph = ph + 6.283185307 * f / SND_RATE
                v = Sin(ph) + .3 * Sin(2 * ph) + .12 * Sin(3 * ph)
                env = .6 + .4 * Exp(-t * 6)
                If i < 300 Then env = env * i / 300
                If i > dur Then env = env * (1 - (i - dur) / rel)
            Case 2
                ph = ph + 6.283185307 * hz / SND_RATE
                v = Sin(ph) - Sin(3 * ph) / 9 + Sin(5 * ph) / 25
                env = .5 + .5 * Exp(-t * 5)
                If i < 200 Then env = env * i / 200
                If i > dur Then env = env * (1 - (i - dur) / rel)
            Case 3
                ph = ph + 6.283185307 * hz / SND_RATE
                v = Sin(ph) + .25 * Sin(2 * ph) * Exp(-t * 12)
                env = Exp(-t * 7)
                If i < 80 Then env = env * i / 80
            Case 4
                ph = ph + 6.283185307 * hz / SND_RATE
                v = Sin(ph) + .3 * Sin(2.76 * ph) * Exp(-t * 4) + .12 * Sin(5.4 * ph) * Exp(-t * 9)
                env = Exp(-t * 2.4)
                If i < 120 Then env = env * i / 120
            Case 5
                ph = ph + 6.283185307 * hz / SND_RATE
                v = Sin(ph) + .35 * Sin(4 * ph) * Exp(-t * 30)
                env = Exp(-t * 7)
                If i < 60 Then env = env * i / 60
            Case 6
                f = 45 + 75 * Exp(-t * 30)
                ph = ph + 6.283185307 * f / SND_RATE
                v = Sin(ph)
                env = Exp(-t * 18)
                If i < 40 Then env = env * i / 40
            Case 7
                nz = Rnd * 2 - 1
                v = nz - prev: prev = nz
                env = Exp(-t * 70)
        End Select
        env = env * (1 - i / n) ' always fade to silence, no clicks
        buf((st + i) Mod total) = buf((st + i) Mod total) + v * env * vol
    Next
End Sub

Sub sndNew (buf() As Single, seconds As Single)
    ReDim buf(0 To Int(seconds * SND_RATE) - 1) As Single
End Sub

' One soft sine tone gliding from f1 to f2 Hz.
Sub sndVoice (buf() As Single, f1 As Single, f2 As Single, delay As Single, length As Single, vol As Single)
    Dim i As Long, n As Long, start As Long, t As Single, f As Single
    Dim phase As Double, env As Single
    Const ATTACK = .006
    start = Int(delay * SND_RATE)
    n = Int(length * SND_RATE)
    For i = 0 To n - 1
        If start + i > UBound(buf) Then Exit For
        t = i / SND_RATE
        f = f1 + (f2 - f1) * (i / n) ' linear glide
        phase = phase + 6.283185307 * f / SND_RATE
        If t < ATTACK Then env = t / ATTACK Else env = Exp(-5 * (t - ATTACK) / length)
        env = env * (1 - i / n) ' reach silence exactly at the end, no click
        buf(start + i) = buf(start + i) + Sin(phase) * env * vol
    Next
End Sub

' A slurred phrase on a reedy voice: one continuous tone that slides into
' each note (no gaps), with vibrato swelling on the held ones.
'   notes: name+octave:seconds, e.g. "A4:.06 E5:.2"
Sub sndSlur (buf() As Single, notes As String, vol As Single)
    Dim i As Long, j As Long, at As Long, n As Long, q As Long, tok As String, total As Long
    Dim hz As Single, prevHz As Single, f As Single, ph As Double, env As Single, t As Single
    Dim slide As Long, k As Long
    slide = Int(.018 * SND_RATE)
    total = UBound(buf) + 1
    Do
        tok = wordOf(notes, j)
        If tok = "" Then Exit Do
        q = InStr(tok, ":")
        k = noteSemi(Left$(tok, q - 1)) + 12 * (Val(Mid$(tok, q - 1, 1)) + 1)
        hz = 440 * 2 ^ ((k - 69) / 12)
        If prevHz = 0 Then prevHz = hz * .94 ' scoop up into the first note
        n = Int(Val(Mid$(tok, q + 1)) * SND_RATE)
        For i = 0 To n - 1
            If at >= total Then Exit Do
            t = i / SND_RATE
            f = hz
            If i < slide Then f = prevHz + (hz - prevHz) * i / slide
            env = t * 8: If env > 1 Then env = 1
            f = f * (1 + .012 * Sin(t * 38) * env) ' vibrato swells in
            ph = ph + 6.283185307 * f / SND_RATE
            env = 1
            If at < 200 Then env = at / 200
            buf(at) = (Sin(ph) + .45 * Sin(2 * ph) + .3 * Sin(3 * ph) + .12 * Sin(5 * ph)) * env * vol
            at = at + 1
        Next
        prevHz = hz: j = j + 1
    Loop
    ' fade the last note out over what's left of the buffer
    n = total - at
    For i = 0 To n - 1
        t = i / SND_RATE
        f = hz * (1 + .012 * Sin((t + .25) * 38))
        ph = ph + 6.283185307 * f / SND_RATE
        buf(at + i) = (Sin(ph) + .45 * Sin(2 * ph) + .3 * Sin(3 * ph) + .12 * Sin(5 * ph)) * vol * (1 - i / n) ^ 2
    Next
End Sub

' 16-bit mono WAV.
Sub sndSaveWav (buf() As Single, fileName As String)
    Dim i As Long, v As Long, d As String, h As String, ff As Long
    ' (appending rather than Mid$(d, ...) = MKI$(v): QBJS can't compile a Mid$
    ' statement with a function call on its right side)
    For i = 0 To UBound(buf)
        v = buf(i) * 32767
        If v > 32767 Then v = 32767
        If v < -32768 Then v = -32768
        d = d + MKI$(v)
    Next
    h = "RIFF" + MKL$(36 + Len(d)) + "WAVE"
    h = h + "fmt " + MKL$(16) + MKI$(1) + MKI$(1) + MKL$(SND_RATE) + MKL$(SND_RATE * 2) + MKI$(2) + MKI$(16)
    h = h + "data" + MKL$(Len(d))
    ff = FreeFile
    Open fileName For Binary As #ff
    Put #ff, , h
    Put #ff, , d
    Close #ff
End Sub
$End If

' Native builds read sfx/ next to the program. In the browser (QBJS) the
' files come from the project if they were added to it, otherwise from the
' GitHub repo through jsDelivr, so sharing just the .bas still has sound.
' The link is pinned to the commit that last changed sfx/; update it (and
' push) after remaking the sounds. n is the file name; .wav can be left out.
Function sfxPath$ (n As String)
    Dim f As String
    f = n
    If InStr(f, ".") = 0 Then f = f + ".wav"
    sfxPath$ = "sfx/" + f
$If WEB Then
    If Not _FileExists(sfxPath$) Then
        sfxPath$ = "https://cdn.jsdelivr.net/gh/FellippeHeitor/Platform@534d6f9f3039f8494a7bdb9f5d24bbf1b8f33ab0/sfx/" + f
    End If
$End If
End Function

Sub sfx (n As Long)
    If muted Or headless Then Exit Sub
    If sounds(n) <= 0 Then Exit Sub
    ' a copy lets the same sound overlap itself; in QBJS that makes a new audio
    ' element each time, suspected of dropping frames, so there a sound
    ' that's still playing is left to finish instead
$If WEB Then
    _SndPlay sounds(n)
$Else
    _SndPlayCopy sounds(n)
$End If
End Sub
