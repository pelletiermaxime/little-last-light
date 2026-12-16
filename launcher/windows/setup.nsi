Unicode true
RequestExecutionLevel user
ManifestDPIAware true
!include LogicLib.nsh
!include nsDialogs.nsh
!include FileFunc.nsh
!include x64.nsh
!ifdef ALPHA
  !define APP "Little Last Light Alpha"
  !define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\LittleLastLightAlpha"
!else
  !define APP "Little Last Light"
  !define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\LittleLastLight"
!endif
!define DEST "$LOCALAPPDATA\Programs\${APP}"
Name "${APP}"
Caption "${APP} Setup"
BrandingText "${APP}  ·  ${VERSION}"
InstallButtonText "Install"
Icon "${ICON}"
UninstallIcon "${ICON}"
OutFile "${SETUP}"
VIProductVersion "${VERSION}.0"
VIAddVersionKey ProductName "${APP}"
VIAddVersionKey FileDescription "${APP} Setup"
VIAddVersionKey FileVersion "${VERSION}"
VIAddVersionKey LegalCopyright "Little Last Light contributors"
AutoCloseWindow true
ShowInstDetails nevershow
Page custom Welcome Choices
Page instfiles
UninstallText "Remove ${APP}, its shortcuts and downloaded game builds? Your saves and records will be kept."
UninstPage uninstConfirm
UninstPage instfiles

Var menu
Var deskLink
Var auto
Var portable
Var updating
Var stage
Var attempts

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "Little Last Light needs 64-bit Windows." /SD IDOK
    Abort
  ${EndIf}
  SetShellVarContext current
  StrCpy $INSTDIR "${DEST}"
  StrCpy $menu 1
  StrCpy $deskLink 0
  StrCpy $portable 0
  StrCpy $auto 1
  ${GetParameters} $0
  ${If} $0 == "/S /UPDATE"
    IfFileExists "$INSTDIR\Uninstall.exe" +2
      Abort
    StrCpy $updating 1
  ${EndIf}
FunctionEnd

Function TogglePortable
  ${NSD_GetState} $portable $0
  IntOp $0 $0 ^ 1
  EnableWindow $menu $0
  EnableWindow $deskLink $0
  GetDlgItem $1 $HWNDPARENT 1
  ${If} $0 == 1
    SendMessage $1 ${WM_SETTEXT} 0 "STR:Install"
  ${Else}
    SendMessage $1 ${WM_SETTEXT} 0 "STR:Extract"
  ${EndIf}
FunctionEnd

Function Welcome
  nsDialogs::Create 1018
  Pop $0
  ${NSD_CreateLabel} 0 0 100% 16u "Welcome to ${APP}"
  Pop $0
  CreateFont $1 "Segoe UI" 12 600
  SendMessage $0 ${WM_SETFONT} $1 1
  !ifdef ALPHA
    ${NSD_CreateLabel} 0 19u 100% 24u "The game is included. For future updates, install GitHub CLI and run gh auth login once."
  !else
    ${NSD_CreateLabel} 0 19u 100% 24u "Setup opens the launcher and downloads the game if needed. Choose Play when you're ready."
  !endif
  Pop $0
  ${NSD_CreateCheckbox} 6u 43u 96% 12u "Add ${APP} to the Start menu"
  Pop $menu
  ${NSD_Check} $menu
  ${NSD_CreateCheckbox} 6u 59u 96% 12u "Create a desktop shortcut"
  Pop $deskLink
  ${NSD_CreateCheckbox} 6u 75u 96% 12u "Keep the game automatically updated"
  Pop $auto
  ${NSD_Check} $auto
  ${NSD_CreateCheckbox} 6u 94u 96% 12u "Portable launcher (choose a folder, no shortcuts)"
  Pop $portable
  ${NSD_OnClick} $portable TogglePortable
  ${NSD_CreateLabel} 0 110u 100% 14u "Game downloads and saves stay in your Windows profile."
  Pop $0
  Call TogglePortable
  nsDialogs::Show
FunctionEnd

Function Choices
  ${NSD_GetState} $portable $0
  ${If} $0 == 1
    nsDialogs::SelectFolderDialog "Choose where to extract the launcher" "$PROFILE"
    Pop $1
    ${If} $1 == error
      Abort
    ${EndIf}
    StrCpy $INSTDIR "$1\${APP} Portable"
    ${If} ${FileExists} "$INSTDIR\*.*"
      MessageBox MB_OK "Please choose a location without an existing ${APP} Portable folder."
      Abort
    ${EndIf}
  ${EndIf}
  ${NSD_GetState} $portable $portable
  ${NSD_GetState} $menu $menu
  ${NSD_GetState} $deskLink $deskLink
  ${NSD_GetState} $auto $auto
FunctionEnd

; Swap only our own files. Unrelated files in the install directory stay put.
!macro Payload action
  !insertmacro ${action} "${APP}.exe"
  !insertmacro ${action} "keeper.exe"
  !insertmacro ${action} "LICENSE.txt"
  !insertmacro ${action} "GO-LICENSE.txt"
  !insertmacro ${action} "THIRD_PARTY_NOTICES.txt"
  !insertmacro ${action} "lantern.svg"
  ${If} $portable != 1
    !insertmacro ${action} "Shortcuts.exe"
    !insertmacro ${action} "Uninstall.exe"
  ${EndIf}
!macroend
!macro Swap file
  ClearErrors
  ${If} ${FileExists} "$INSTDIR\${file}"
    Rename "$INSTDIR\${file}" "$stage\old-${file}"
    IfErrors restore
  ${EndIf}
  Rename "$stage\${file}" "$INSTDIR\${file}"
  IfErrors restore
!macroend
!macro Restore file
  ${Unless} ${FileExists} "$stage\${file}"
    Rename "$INSTDIR\${file}" "$stage\${file}"
  ${EndUnless}
  ${If} ${FileExists} "$stage\old-${file}"
    Rename "$stage\old-${file}" "$INSTDIR\${file}"
  ${EndIf}
!macroend
!macro Remove file
  Delete "$INSTDIR\${file}"
!macroend

; Renaming a running executable can succeed even when deletion is blocked.
!macro CheckClosed
  ClearErrors
  ${If} ${FileExists} "$INSTDIR\${APP}.exe"
    System::Call 'kernel32::CreateFileW(w "$INSTDIR\${APP}.exe", i 0x40000000, i 0, p 0, i 3, i 0, p 0) p.r0'
    ${If} $0 P= -1
      SetErrors
    ${Else}
      System::Call 'kernel32::CloseHandle(p r0)'
    ${EndIf}
  ${EndIf}
!macroend

Section
  SetOutPath "$INSTDIR"
  GetTempFileName $stage "$INSTDIR"
  IfErrors failed
  Delete "$stage"
  SetOutPath "$stage"
  File "${SOURCE}/${APP}.exe"
  File "${SOURCE}/keeper.exe"
  File "${SOURCE}/LICENSE.txt"
  File "${SOURCE}/GO-LICENSE.txt"
  File "${SOURCE}/THIRD_PARTY_NOTICES.txt"
  File "${SOURCE}/lantern.svg"
  ${If} $portable != 1
    File "${OUT}/Shortcuts.exe"
    WriteUninstaller "$stage\Uninstall.exe"
    IfErrors failed
  ${EndIf}
  SetOutPath "$INSTDIR"
  StrCpy $attempts 40
  retry:
    !insertmacro CheckClosed
    IfErrors waitForExit
    !insertmacro Payload Swap
    Goto installed
  restore:
    !insertmacro Payload Restore
  waitForExit:
    IntOp $attempts $attempts - 1
    ${If} $attempts > 0
      Sleep 250
      Goto retry
    ${EndIf}
    RMDir /r "$stage"
  failed:
    MessageBox MB_ICONSTOP|MB_OK "Could not install Little Last Light. Close the launcher and game, check free space and try again." /SD IDOK
    Abort
  installed:
  !ifdef ALPHA
    InitPluginsDir
    File "/oname=$PLUGINSDIR\game.zip" "${BUNDLE}"
    ClearErrors
    ExecWait '"$INSTDIR\keeper.exe" --seed "$PLUGINSDIR\game.zip"' $0
    ${If} ${Errors}
    ${OrIf} $0 != 0
      !insertmacro Payload Restore
      RMDir /r "$stage"
      Goto failed
    ${EndIf}
  !endif
  RMDir /r "$stage"
  ${If} $portable != 1
    WriteRegStr HKCU "${KEY}" "DisplayName" "${APP}"
    WriteRegStr HKCU "${KEY}" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\${APP}.exe"
    WriteRegStr HKCU "${KEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
    WriteRegDWORD HKCU "${KEY}" "NoModify" 1
    WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
    ${If} $updating == 1
      Exec '"$INSTDIR\${APP}.exe" -- --updated'
      Return
    ${EndIf}
    ${If} $menu == 1
      ExecWait '"$INSTDIR\Shortcuts.exe" menu-on'
    ${Else}
      ExecWait '"$INSTDIR\Shortcuts.exe" menu-off'
    ${EndIf}
    ${If} $deskLink == 1
      ExecWait '"$INSTDIR\Shortcuts.exe" desktop-on'
    ${Else}
      ExecWait '"$INSTDIR\Shortcuts.exe" desktop-off'
    ${EndIf}
  ${EndIf}
  IfSilent +2
    Exec '"$INSTDIR\${APP}.exe" -- --from-setup --auto=$auto'
SectionEnd

Section Uninstall
  SetShellVarContext current
  StrCpy $INSTDIR "${DEST}"
  SetOutPath "$TEMP"
  !insertmacro CheckClosed
  ${If} ${Errors}
    MessageBox MB_ICONSTOP|MB_OK "Close Little Last Light before uninstalling." /SD IDOK
    Abort
  ${EndIf}
  ClearErrors
  ExecWait '"$INSTDIR\keeper.exe" --remove-builds' $0
  ${If} ${Errors}
  ${OrIf} $0 != 0
    MessageBox MB_ICONSTOP|MB_OK "Close the game and launcher before uninstalling." /SD IDOK
    Abort
  ${EndIf}
  ExecWait '"$INSTDIR\Shortcuts.exe" menu-off'
  ExecWait '"$INSTDIR\Shortcuts.exe" desktop-off'
  !insertmacro Payload Remove
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${KEY}"
SectionEnd
