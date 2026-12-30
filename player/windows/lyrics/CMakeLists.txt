# Small WPF overlay, built with the .NET Framework compiler shipped with Windows.
file(TO_CMAKE_PATH "$ENV{WINDIR}/Microsoft.NET/Framework64/v4.0.30319" FX)
set(OVERLAY "${CMAKE_CURRENT_BINARY_DIR}/MyuneLyrics.exe")
set(MANIFEST "${CMAKE_CURRENT_SOURCE_DIR}/../runner/runner.exe.manifest")
add_custom_command(OUTPUT "${OVERLAY}"
  COMMAND "${FX}/csc.exe" /nologo /codepage:65001 /optimize+ /target:winexe
    "/out:${OVERLAY}" "/win32manifest:${MANIFEST}"
    "/r:${FX}/WPF/WindowsBase.dll" "/r:${FX}/WPF/PresentationCore.dll"
    "/r:${FX}/WPF/PresentationFramework.dll" "/r:${FX}/System.Xaml.dll"
    "/r:${FX}/System.Windows.Forms.dll" "/r:${FX}/System.Drawing.dll"
    "/r:${FX}/System.Web.Extensions.dll" "${CMAKE_CURRENT_SOURCE_DIR}/MyuneLyrics.cs"
  DEPENDS MyuneLyrics.cs "${MANIFEST}"
  VERBATIM)
add_custom_target(myune_desktop_lyrics DEPENDS "${OVERLAY}")
add_dependencies(${BINARY_NAME} myune_desktop_lyrics)
