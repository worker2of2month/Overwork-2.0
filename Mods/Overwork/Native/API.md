# UTPRmaster - указатель Lua API 0.6.6 LTS 1

Источник указателя - локальное руководство версии 0.6.6 LTS 1. Статус реализации в C++ проверяется отдельно.
Ищите точное имя с учётом регистра. Скобки обозначают вызов или обработчик. Аргументы, перегрузки, типы и условия доступности приведены по ссылке на главу.

## Боевые скрипты

### [Обработчики событий](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-events.html)

- **Сценарий боя** - `EncounterStarting()`, `EnemyDialogueStarting()`, `EnemyDialogueEnding()`, `DefenseEnding()`, `HandleSpare()`, `HandleFlee()`, `HandleItem()`, `EnteringState()`, `Update()`, `BeforeDeath()`
- **Монстр** - `HandleAttack()`, `OnDeath()`, `OnSpare()`, `BeforeDamageCalculation()`, `BeforeDamageValues()`, `HandleCustomCommand()`
- **Волна** - `Update()`, `EndingWave()`, `OnHit()`
- **Все боевые скрипты** - `OnHit()`, `OnTextAdvance()`

### [Глобальные переменные](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/variables.html)

- **Все боевые скрипты** - `isCYF`, `isRetro`, `safe`, `windows`, `CYFversion`, `LTSversion`
- **Сценарий боя** - `music`, `encountertext`, `nextwaves`, `wavetimer`, `arenasize`, `enemies`, `enemypositions`, `autolinebreak`, `playerskipdocommand`, `unescape`, `flee`, `fleesuccess`, `fleetexts`, `revive`, `deathtext`, `deathmusic`, `Wave`, `noscalerotationbug`
- **Монстр** - `comments`, `commands`, `randomdialogue`, `currentdialogue`, `defensemisstext`, `noattackmisstext`, `cancheck`, `canspare`, `isactive`, `sprite`, `monstersprite`, `dialogbubble`, `dialogueprefix`, `name`, `hp`, `maxhp`, `atk`, `def`, `xp`, `gold`, `check`, `unkillable`, `canmove`, `posx`, `posy`, `font`, `voice`
- **Волна** - `wavename`

### [Функции и состояния боя](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-main.html)

- **Все боевые скрипты** - `DEBUG()`, `EnableDebugger()`, `SetGlobal()`, `GetGlobal()`, `SetRealGlobal()`, `GetRealGlobal()`, `SetAlMightyGlobal()`, `GetAlMightyGlobal()`, `SetFrameBasedMovement()`, `SetAction()`, `AllowPlayerDef()`, `SetPPCollision()`, `BattleDialogue()`, `BattleDialog()`, `CreateState()`, `UnloadSprite()`, `State()`, `GetCurrentState()`, `Flee()`
- **Состояния** - `ACTIONSELECT`, `ENEMYDIALOGUE`, `DEFENDING`, `ATTACKING`, `ENEMYSELECT`, `ACTMENU`, `ITEMMENU`, `MERCYMENU`, `DIALOGRESULT`, `DONE`, `NONE`, `PAUSE`
- **Сценарий боя** - `RandomEncounterText()`, `SetButtonLayer()`, `CreateEnemy()`
- **Монстр** - `SetSprite()`, `SetActive()`, `SetDamage()`, `Kill()`, `Spare()`, `Move()`, `MoveTo()`, `BindToArena()`, `SetBubbleOffset()`, `SetDamageUIOffset()`, `SetSliceAnimOffset()`, `Remove()`
- **Волна** - `EndWave()`

### [Ссылки на скрипты](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-script.html)

- **Вызовы** - `script.GetVar()`, `script.SetVar()`, `script.Call()`
- **Поля и индексация** - `script[имя]`, `script.scriptname`
- **Глобальная ссылка** - `Encounter`

### [Игрок](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-player.html)

- **Поля и индексация** - `Player.x`, `Player.y`, `Player.absx`, `Player.absy`, `Player.sprite`, `Player.hp`, `Player.maxhp`, `Player.maxhpshift`, `Player.atk`, `Player.weapon`, `Player.weaponatk`, `Player.def`, `Player.armor`, `Player.armordef`, `Player.speed`, `Player.name`, `Player.lv`, `Player.lastenemychosen`, `Player.lasthitmultiplier`, `Player.ishurting`, `Player.ismoving`
- **Вызовы** - `Player.Hurt()`, `Player.Heal()`, `Player.SetControlOverride()`, `Player.Move()`, `Player.MoveTo()`, `Player.MoveToAbs()`, `Player.ForceHP()`, `Player.SetMaxHPShift()`, `Player.ResetStats()`, `Player.SetAttackAnim()`, `Player.ResetAttackAnim()`, `Player.ChangeTarget()`, `Player.ForceAttack()`, `Player.MultiTarget()`, `Player.ForceMultiAttack()`, `Player.CheckDeath()`

### [Арена](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-waves.html)

- **Поля и индексация** - `Arena.width`, `Arena.height`, `Arena.x`, `Arena.y`, `Arena.currentwidth`, `Arena.currentheight`, `Arena.currentx`, `Arena.currenty`, `Arena.innerColor`, `Arena.innerColor32`, `Arena.outerColor`, `Arena.outerColor32`, `Arena.isResizing`, `Arena.isMoving`, `Arena.isModifying`
- **Вызовы** - `Arena.Resize()`, `Arena.ResizeImmediate()`, `Arena.Move()`, `Arena.MoveTo()`, `Arena.MoveAndResize()`, `Arena.MoveToAndResize()`, `Arena.Hide()`, `Arena.Show()`

### [Снаряды](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-projectile.html)

- **Вызовы** - `CreateProjectileLayer()`, `CreateProjectile()`, `CreateProjectileAbs()`, `Bullet.ResetCollisionSystem()`, `Bullet.Move()`, `Bullet.MoveTo()`, `Bullet.MoveToAbs()`, `Bullet.Remove()`, `Bullet.SetVar()`, `Bullet.GetVar()`, `Bullet.SendToTop()`, `Bullet.SendToBottom()`, `Bullet.isColliding()`, `Bullet.OnHit()`, `OnHit()`
- **Поля и индексация** - `Bullet.sprite`, `Bullet.x`, `Bullet.y`, `Bullet.absx`, `Bullet.absy`, `Bullet.ppcollision`, `Bullet.ppchanged`, `Bullet.layer`, `Bullet.isactive`, `Bullet[имя]`, `Bullet.isPersistent`

### [Попиксельные столкновения](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/cyf-ppcollision.html)

- **Вызовы** - `SetPPCollision()`, `Bullet.ResetCollisionSystem()`
- **Поля и индексация** - `Bullet.ppcollision`, `Bullet.ppchanged`

### [Инвентарь в бою](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/cyf-inventory.html)

- **Вызовы** - `Inventory.AddItem()`, `Inventory.RemoveItem()`, `Inventory.GetItem()`, `Inventory.GetType()`, `Inventory.SetItem()`, `Inventory.UseItem()`, `Inventory.AddCustomItems()`, `Inventory.SetInventory()`, `Inventory.SetAmount()`
- **Поля и индексация** - `Inventory.ItemCount`, `Inventory.NoDelete`

## Графика и текст

### [Спрайты, анимация и слои](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-animation.html)

- **Вызовы** - `CreateLayer()`, `CreateSprite()`, `sprite.Set()`, `sprite.SetParent()`, `sprite.Mask()`, `sprite.SetPivot()`, `sprite.SetAnchor()`, `sprite.Move()`, `sprite.MoveTo()`, `sprite.MoveToAbs()`, `sprite.Scale()`, `sprite.SetAnimation()`, `sprite.StopAnimation()`, `sprite.SendToTop()`, `sprite.SendToBottom()`, `sprite.MoveBelow()`, `sprite.MoveAbove()`, `sprite.Remove()`, `sprite.SetVar()`, `sprite.GetVar()`, `sprite.Dust()`
- **Поля и индексация** - `sprite.spritename`, `sprite.x`, `sprite.y`, `sprite.z`, `sprite.absx`, `sprite.absy`, `sprite.absz`, `sprite.xscale`, `sprite.yscale`, `sprite.isactive`, `sprite.width`, `sprite.height`, `sprite.xpivot`, `sprite.ypivot`, `sprite.animcomplete`, `sprite.currentframe`, `sprite.currenttime`, `sprite.totaltime`, `sprite.animationspeed`, `sprite.animationpaused`, `sprite.loopmode`, `sprite.color`, `sprite.color32`, `sprite.alpha`, `sprite.alpha32`, `sprite.rotation`, `sprite.layer`, `sprite.shader`, `sprite[имя]`
- **Слои боя** - `Bottom`, `BelowUI`, `BelowArena`, `BasisNewest`, `BelowPlayer`, `ArenaRain`, `ArenaFire`, `ArenaClipped`, `BelowBullet`, `Top`. Слой `ArenaClipped` обрезает спрайты и снаряды по внутренней границе текущей арены. У слоя `ArenaFire` те же боковые и нижняя границы, а верхняя проходит по верху экрана. У слоя `ArenaRain` над ареной открыта вся ширина экрана, а внутри действуют боковые и нижняя границы. Огонь виден перед боссом и позади души.
- **Позиции для нового слоя** - `VeryHighest`, `VeryLowest`
- **Режимы анимации** - `LOOP`, `ONESHOT`, `ONESHOTEMPTY`
- **Режимы маски** - `off`, `box`, `sprite`, `stencil`, `invertedsprite`, `invertedstencil`

### [Интерфейс боя и полосы](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-ui.html)

- **Поля и индексация** - `UI.background`, `UI.namelv`, `UI.hplabel`, `UI.hpbar`, `UI.hptext`, `UI.fightbtn`, `UI.actbtn`, `UI.itembtn`, `UI.mercybtn`, `Bar.background`, `Bar.mask`, `Bar.fill`, `Bar.outline`, `Bar.currentFill`, `Bar.hasOutline`, `Bar.outlineThickness`
- **Вызовы** - `UI.StopUpdate()`, `UI.Hide()`, `UI.RepositionHPElements()`, `UI.Reset()`, `UI.GetCurrentButton()`, `UI.DisableButton()`, `UI.EnableButton()`, `UI.ResetButtonPosition()`, `UI.GetPlayerXPosOnButton()`, `UI.GetPlayerYPosOnButton()`, `UI.SetPlayerXPosOnButton()`, `UI.SetPlayerYPosOnButton()`, `UI.ResetPlayerPosOnButton()`, `UI.SetButtonActiveSprite()`, `UI.ResetButtonActiveSprite()`, `UI.UpdateButtons()`, `CreateBar()`, `CreateBarWithSprites()`, `Bar.SetInstant()`, `Bar.SetLerp()`, `Bar.AddOutline()`, `Bar.RemoveOutline()`, `Bar.Resize()`, `Bar.SetSprites()`, `Bar.SetVisible()`, `Bar.Destroy()`

### [Текстовые объекты](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/cyf-text.html)

- **Вызовы** - `CreateText()`, `Text.Remove()`, `Text.DestroyText()`, `Text.ResetColor()`, `Text.ResetAlpha()`, `Text.GetLetters()`, `Text.SkipLine()`, `Text.lineCount()`, `Text.NextLine()`, `Text.SetWaitTime()`, `Text.SetAutoWaitTimeBetweenTexts()`, `Text.SetParent()`, `Text.SetAnchor()`, `Text.Scale()`, `Text.MoveBelow()`, `Text.MoveAbove()`, `Text.AddText()`, `Text.SetText()`, `Text.SetPause()`, `Text.isPaused()`, `Text.SetVoice()`, `Text.SetFont()`, `Text.SetEffect()`, `Text.ShowBubble()`, `Text.SetTail()`, `Text.SetSpeechThingPositionAndSide()`, `Text.HideBubble()`, `Text.MoveTo()`, `Text.MoveToAbs()`, `Text.GetTextWidth()`, `Text.GetTextHeight()`
- **Поля и индексация** - `Text.isactive`, `Text.progressmode`, `Text.deleteWhenFinished`, `Text.x`, `Text.y`, `Text.absx`, `Text.absy`, `Text.textMaxWidth`, `Text.bubbleHeight`, `Text.layer`, `Text.color`, `Text.color32`, `Text.alpha`, `Text.alpha32`, `Text.currentReferenceCharacter`, `Text.currentLine`, `Text.lineComplete`, `Text.allLinesComplete`, `Text.xscale`, `Text.yscale`
- **Режимы показа текста** - `auto`, `manual`, `none`

### [Команды внутри текста](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-text.html)

- **Мгновенные** - `[color:rrggbb]`, `[color]`, `[alpha:aa]`, `[alpha]`, `[starcolor:rrggbb]`, `[effect:x]`, `[effect:x,intensity]`, `[lettereffect:x]`, `[lettereffect:x,intensity]`, `[font:x]`, `[charspacing:number]`, `[charspacing:default]`, `[linespacing:number]`
- **При выводе** - `[noskip]`, `[noskip:off]`, `[instant]`, `[instant:allowcommand]`, `[instant:stop]`, `[instant:stopall]`, `[w:x]`, `[waitall:x]`, `[voice:filename]`, `[novoice]`, `[next]`, `[finished]`, `[nextthisnow]`, `[waitfor:key]`, `[func:x]`, `[func:x,argument]`, `[func:x,{argument1, argument2...}]`, `[speed:x]`, `[letters:x]`, `[name]`, `[music:x]`, `[sound:x]`, `[mugshot:face]`, `[mugshot:null]`, `[mugshot:{face1,face2,...,time}]`, `[health:x,y]`
- **Метки команд** - `skipover`, `skiponly`

### [Шейдеры и матрицы](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/shaders-object.html)

- **Поля и индексация** - `sprite.shader`, `Misc.ScreenShader`, `shader.isactive`
- **Вызовы** - `shader.Set()`, `shader.Test()`, `shader.Revert()`, `shader.SetWrapMode()`, `shader.HasProperty()`, `shader.EnableKeyword()`, `shader.DisableKeyword()`, `shader.GetColor()`, `shader.SetColor()`, `shader.GetFloat()`, `shader.SetFloat()`, `shader.GetInt()`, `shader.SetInt()`, `shader.SetTexture()`, `shader.GetVector()`, `shader.SetVector()`, `shader.GetColorArray()`, `shader.SetColorArray()`, `shader.GetFloatArray()`, `shader.SetFloatArray()`, `shader.GetVectorArray()`, `shader.SetVectorArray()`, `shader.Matrix()`, `shader.GetMatrix()`, `shader.SetMatrix()`, `shader.GetMatrixArray()`, `shader.SetMatrixArray()`
- **Индексация матрицы (строка, столбец)** - `matrix[1, 2]`

## Звук, ввод и системные функции

### [Музыка и звуки](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-audio.html)

- **Поля и индексация** - `Audio.playtime`, `Audio.totaltime`, `Audio.isPlaying`, `Audio[имя]`
- **Вызовы** - `Audio.Play()`, `Audio.Stop()`, `Audio.Pause()`, `Audio.Unpause()`, `Audio.Volume()`, `Audio.Pitch()`, `Audio.LoadFile()`, `Audio.PlaySound()`, `Audio.StopAll()`, `Audio.PauseAll()`, `Audio.UnpauseAll()`, `Audio.SetSoundDictionary()`, `Audio.GetSoundDictionary()`

### [Аудиоканалы](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-newaudio.html)

- **Вызовы** - `NewAudio.CreateChannel()`, `NewAudio.DestroyChannel()`, `NewAudio.Exists()`, `NewAudio.GetAudioName()`, `NewAudio.GetTotalTime()`, `NewAudio.GetPlayTime()`, `NewAudio.GetCurrentTime()`, `NewAudio.PlayMusic()`, `NewAudio.PlaySound()`, `NewAudio.PlayVoice()`, `NewAudio.SetPitch()`, `NewAudio.GetPitch()`, `NewAudio.SetVolume()`, `NewAudio.GetVolume()`, `NewAudio.Play()`, `NewAudio.Stop()`, `NewAudio.Pause()`, `NewAudio.Unpause()`, `NewAudio.SetPlayTime()`, `NewAudio.isStopped()`, `NewAudio.StopAll()`, `NewAudio.PauseAll()`, `NewAudio.UnpauseAll()`

### [Ввод](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-input.html)

- **Поля и индексация** - `Input.Confirm`, `Input.Cancel`, `Input.Menu`, `Input.Up`, `Input.Down`, `Input.Left`, `Input.Right`, `Input.MousePosX`, `Input.MousePosY`, `Input.IsMouseInWindow`, `Input.MouseScroll`
- **Вызовы** - `Input.GetKey()`

### [Идентификаторы клавиш и мыши](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-keys.html)

- **Коды для Input.GetKey()** - `A`, `B`, `C`, `D`, `E`, `F`, `G`, `H`, `I`, `J`, `K`, `L`, `M`, `N`, `O`, `P`, `Q`, `R`, `S`, `T`, `U`, `V`, `W`, `X`, `Y`, `Z`, `F1`, `F2`, `F3`, `F4`, `F5`, `F6`, `F7`, `F8`, `F9`, `F10`, `F11`, `F12`, `F13`, `F14`, `F15`, `Alpha1`, `Alpha2`, `Alpha3`, `Alpha4`, `Alpha5`, `Alpha6`, `Alpha7`, `Alpha8`, `Alpha9`, `Alpha0`, `Keypad1`, `Keypad2`, `Keypad3`, `Keypad4`, `Keypad5`, `Keypad6`, `Keypad7`, `Keypad8`, `Keypad9`, `Keypad0`, `KeypadPeriod`, `KeypadDivide`, `KeypadMultiply`, `KeypadMinus`, `KeypadPlus`, `KeypadEnter`, `KeypadEquals`, `UpArrow`, `DownArrow`, `RightArrow`, `LeftArrow`, `Backspace`, `Tab`, `Return`, `Pause`, `Space`, `Escape`, `Exclaim`, `At`, `Hash`, `Dollar`, `Caret`, `Ampersand`, `Asterisk`, `LeftParen`, `RightParen`, `Minus`, `Plus`, `Underscore`, `Equals`, `Colon`, `Semicolon`, `DoubleQuote`, `Quote`, `Comma`, `Period`, `Backslash`, `Slash`, `Question`, `Less`, `Greater`, `LeftBracket`, `RightBracket`, `BackQuote`, `Insert`, `Home`, `Delete`, `End`, `PageUp`, `PageDown`, `Numlock`, `CapsLock`, `ScrollLock`, `RightShift`, `LeftShift`, `RightControl`, `LeftControl`, `RightAlt`, `LeftAlt`, `RightCommand`, `LeftCommand`, `RightApple`, `LeftApple`, `RightWindows`, `LeftWindows`, `AltGr`, `SysReq`, `Break`, `Menu`, `Mouse0`, `Mouse1`, `Mouse2`, `Mouse3`, `Mouse4`, `Mouse5`, `Mouse6`

### [Время](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-time.html)

- **Поля и индексация** - `Time.time`, `Time.dt`, `Time.mult`, `Time.wave`, `Time.frameCount`, `Time.timeScale`

### [Окно, камера и файлы](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-misc.html)

- **Поля и индексация** - `Misc.MachineName`, `Misc.OSType`, `Misc.ScreenShader`, `Misc.cameraX`, `Misc.cameraY`, `Misc.FullScreen`, `Misc.WindowWidth`, `Misc.WindowHeight`, `Misc.ScreenWidth`, `Misc.ScreenHeight`, `Misc.MonitorWidth`, `Misc.MonitorHeight`, `Misc.debuggerX`, `Misc.debuggerY`, `Misc.debuggerAbsX`, `Misc.debuggerAbsY`, `Misc.isDebuggerAttachedToCamera`, `Misc.WindowName`, `Misc.WindowX`, `Misc.WindowY`, `File.openMode`, `File.lineCount`, `File.filePath`
- **Вызовы** - `Misc.ShakeScreen()`, `Misc.StopShake()`, `Misc.MoveCamera()`, `Misc.MoveCameraTo()`, `Misc.ResetCamera()`, `Misc.ResizeWindow()`, `Misc.SetWideFullscreen()`, `Misc.DestroyWindow()`, `Misc.MoveDebugger()`, `Misc.MoveDebuggerTo()`, `Misc.MoveDebuggerToAbs()`, `Misc.MoveWindow()`, `Misc.MoveWindowTo()`, `Misc.FileExists()`, `Misc.ListDir()`, `Misc.DirExists()`, `Misc.CreateDir()`, `Misc.MoveDir()`, `Misc.RemoveDir()`, `Misc.OpenFile()`, `File.Move()`, `File.Copy()`, `File.ReadLine()`, `File.ReadLines()`, `File.ReadBytes()`, `File.Write()`, `File.ReplaceLine()`, `File.DeleteLine()`, `File.WriteBytes()`, `File.Delete()`

### [Присутствие в Discord](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/api-functions-discord.html)

- **Вызовы** - `Discord.SetName()`, `Discord.ClearName()`, `Discord.SetDetails()`, `Discord.ClearDetails()`, `Discord.SetTime()`, `Discord.ClearTime()`

## Overworld

### [Общие функции и переменные](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld.html)

- **Вызовы** - `DEBUG()`, `EnableDebugger()`
- **Переменные** - `isCYF`, `safe`, `windows`, `CYFversion`, `playerskipdocommand`
- **Общие объекты и хранилища** - `Audio`, `NewAudio`, `Inventory`, `Input`, `Misc`, `Time`, `RealGlobals`, `AlMightyGlobals`
- **Общие вызовы и события** - `CreateSprite()`, `CreateLayer()`, `CreateText()`, `OnTextAdvance()`

### [Страницы и триггеры событий](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-howto-event.html)

- **Обработчики страниц** - `EventPage0()`, `EventPage1()`, `EventPage2()`
- **Типы триггеров (0–3)** - `Confirm Button`, `Touch`, `Automatic`, `Parallel Process`
- Номер после `EventPage` соответствует странице события. При загрузке карты вызывается `EventPage0()`.

### [Диалоги, звук и смена сцен](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-general.html)

- **Вызовы** - `General.SetDialog()`, `General.SetChoice()`, `General.EndDialog()`, `General.Wait()`, `General.WaitForInput()`, `General.GameOver()`, `General.PlayBGM()`, `General.StopBGM()`, `General.PlaySound()`, `General.Save()`, `General.SaveAt(name)`, `General.TitleScreen()`, `General.SetBattle()`, `General.EnterShop()`
- **Результат выбора** - `lastChoice`

### [Объект события](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-event.html)

- **Вызовы** - `Event.Exists()`, `Event.Teleport()`, `Event.MoveToPoint()`, `Event.isMoving()`, `Event.SetAnimHeader()`, `Event.GetAnimHeader()`, `Event.GetDirection()`, `Event.SetDirection()`, `Event.Rotate()`, `Event.isRotating()`, `Event.Stop()`, `Event.StopCoroutine()`, `Event.Remove()`, `Event.SetPage()`, `Event.GetPage()`, `Event.GetSprite()`, `Event.CenterOnCamera()`, `Event.GetName()`, `Event.GetPosition()`, `Event.IgnoreCollision()`, `Event.SetSpeed()`, `Event.GetSpeed()`
- **Специальные имена** - `Player`, `thisevent`

### [Игрок на карте](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-player.html)

- **Вызовы** - `Player.GetLevel()`, `Player.SetLevel()`, `Player.GetHP()`, `Player.SetHP()`, `Player.GetMaxHP()`, `Player.SetMaxHP()`, `Player.ResetMaxHP()`, `Player.GetName()`, `Player.SetName()`, `Player.GetWeaponATK()`, `Player.GetArmorDEF()`, `Player.GetATK()`, `Player.GetDEF()`, `Player.GetGold()`, `Player.SetGold()`, `Player.GetWeapon()`, `Player.SetWeapon()`, `Player.GetArmor()`, `Player.SetArmor()`, `Player.GetEXP()`, `Player.SetEXP()`, `Player.ForceHP()`, `Player.Hurt()`, `Player.Heal()`, `Player.CanMove()`, `Player.Teleport()`

### [Карты и сохранённые параметры](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-map.html)

- **Вызовы** - `Map.GetName()`, `Map.GetSaveName()`, `Map.HasPlayerBeenInMap()`, `Map.GetMusic()`, `Map.SetMusic()`, `Map.GetModToLoad()`, `Map.SetModToLoad()`, `Map.GetNoRandomEncounter()`, `Map.SetNoRandomEncounter()`, `Map.GetMusicKept()`, `Map.SetMusicKept()`, `Map.GetMusicMap()`, `Map.SetMusicMap()`, `Map.GetModToLoadMap()`, `Map.SetModToLoadMap()`, `Map.GetNoRandomEncounterMap()`, `Map.SetNoRandomEncounterMap()`, `Map.GetMusicKeptMap()`, `Map.SetMusicKeptMap()`

### [Экран и камера](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-screen.html)

- **Вызовы** - `Screen.DispImg()`, `Screen.SupprImg()`, `Screen.SetTone()`, `Screen.Flash()`, `Screen.CenterEventOnCamera()`, `Screen.MoveCamera()`, `Screen.ResetCameraPosition()`

### [Инвентарь на карте](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-object-inventory.html)

- **Вызовы** - `Inventory.SetWeapon()`, `Inventory.SetArmor()`, `Inventory.AddItem()`, `Inventory.RemoveItem()`, `Inventory.IsItemInTheInventory()`, `Inventory.ItemExists()`, `Inventory.GetItemID()`, `Inventory.GetItemCount()`, `Inventory.SpawnBoxMenu()`

### [Магазины](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-howto-shop.html)

- **Состояния** - `MENU`, `BUY`, `BUYCONFIRM`, `SELL`, `SELLCONFIRM`, `TALK`, `TALKINPROGRESS`, `EXIT`, `INTERRUPT`
- **Вызовы** - `General.EnterShop()`, `Interrupt()`
- **Переменные магазина** - `background`, `returnscene`, `returnpos`, `returndir`, `music`, `buylist`, `talklist`, `maintalk`, `buytalk`, `talktalk`, `exittalk`, `playerskipdocommand`
- **События магазина** - `Start()`, `Update()`, `EnterMenu()`, `EnterBuy()`, `SuccessBuy()`, `FailBuy()`, `ReturnBuy()`, `EnterSell()`, `SuccessSell()`, `FailSell()`, `ReturnSell()`, `EnterTalk()`, `SuccessTalk()`, `EnterExit()`, `OnInterrupt()`
- **Общие объекты и хранилища** - `Audio`, `NewAudio`, `Inventory`, `Input`, `Misc`, `Time`, `RealGlobals`, `AlMightyGlobals`
- **Общие переменные** - `isCYF`, `safe`, `windows`, `CYFversion`
- **Общие вызовы и события** - `CreateSprite()`, `CreateLayer()`, `CreateText()`, `OnTextAdvance()`
- **Слои магазина** - `Bottom`, `BelowUI`, `BelowPlayer`, `Top`

## Настройка и справочные материалы

- [Обозначения и области доступности API](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/howtoread.html)
- [Структура мода и каталоги ресурсов](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/basic.html)
- [Управление движком](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/controls.html)
- [Термины](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/terms.html)
- [Настройка Unity и сборка оригинального движка](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/unity.html)
- [Создание карты](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-howto-map.html)
- [Анимация события в Unity](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/overworld-howto-animevent.html)
- [Подключение пакетов шейдеров](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/shaders.html)
- [Свойства, ключевые слова и шаблон шейдера](../../../%44%6F%63%75%6D%65%6E%74%61%74%69%6F%6E%20%43%59%46%20%30%2E%36%2E%36%20%4C%54%53%20%31/pages/shaders-coding.html)
