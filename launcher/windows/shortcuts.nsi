; Shared by Setup, launcher settings and uninstall.
Unicode true
RequestExecutionLevel user
SilentInstall silent
!ifdef ALPHA
  !define APP "Little Last Light Alpha"
!else
  !define APP "Little Last Light"
!endif
Name "${APP} shortcuts"
OutFile "${OUT}/Shortcuts.exe"
Icon "${ICON}"
!include FileFunc.nsh
!include LogicLib.nsh
!include Win\COM.nsh

Var command
Var flags
Var link
Var target

; Leave shortcuts to other copies or unrelated applications alone.
Function ReadTarget
  StrCpy $target ""
  !insertmacro ComHlpr_CreateInProcInstance ${CLSID_ShellLink} ${IID_IShellLink} r0 ""
  ${If} $0 P<> 0
    ${IUnknown::QueryInterface} $0 '("${IID_IPersistFile}",.r1)'
    ${If} $1 P<> 0
      ${IPersistFile::Load} $1 '("$link",0).r2'
      ${If} $2 = 0
        ${IShellLink::GetPath} $0 '(.r3,${NSIS_MAX_STRLEN},0,0).r2'
        ${If} $2 = 0
          StrCpy $target $3
        ${EndIf}
      ${EndIf}
      ${IUnknown::Release} $1 ""
    ${EndIf}
    ${IUnknown::Release} $0 ""
  ${EndIf}
FunctionEnd

!macro Shortcut folder option bit
  StrCpy $link "${folder}\${APP}.lnk"
  ${If} ${FileExists} "$link"
    Call ReadTarget
    ${If} $target == "$EXEDIR\${APP}.exe"
      ${If} $command == "${option}-off"
        Delete "$link"
        ${If} ${FileExists} "$link"
          IntOp $flags $flags | ${bit}
        ${EndIf}
      ${Else}
        IntOp $flags $flags | ${bit}
      ${EndIf}
    ${EndIf}
  ${ElseIf} $command == "${option}-on"
    ClearErrors
    CreateShortcut "$link" "$EXEDIR\${APP}.exe"
    ${Unless} ${Errors}
      IntOp $flags $flags | ${bit}
    ${EndUnless}
  ${EndIf}
!macroend

Section
  SetShellVarContext current
  SetOutPath "$EXEDIR"
  ${GetParameters} $command
  StrCpy $flags 0
  !insertmacro Shortcut "$SMPROGRAMS" menu 1
  !insertmacro Shortcut "$DESKTOP" desktop 2
  SetErrorLevel $flags
SectionEnd
