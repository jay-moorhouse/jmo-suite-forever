Jmo Suite release workflow

1. Make and test the addon changes.
2. Bump the Version in JmoSuite.toc.
3. Add the same version at the top of release/notes.json with user-facing changes.
   Keep previous entries: the in-game popup needs them for users who skip updates.
4. Run release/Build-Release.ps1. It validates versions, generates ReleaseNotes.lua,
   and creates dist/JmoSuite-VERSION.zip and a matching CurseForge changelog.
   The ZIP includes LICENSE.txt, README.txt, NOTICE.txt and CHANGELOG.txt.
   Keep the JmoSuite folder/TOC and saved-variable names stable across updates.
5. Run the addon regression checks after generating ReleaseNotes.lua.
6. Upload the ZIP to your CurseForge project and select the supported Forever version.

Optional API upload (PowerShell 7):
  ./release/Build-Release.ps1 -Upload -ProjectId YOUR_PROJECT_ID -GameVersionIds YOUR_VERSION_ID

Configure CURSEFORGE_API_TOKEN in the publishing environment. Do not put the token
in Lua files, notes.json, a ZIP, or chat. The script does not save it in the addon.
The project and supported game-version IDs come from CurseForge, not the TOC interface number.
API documentation: https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api

The popup is account-wide and shown once per newer version, after combat.
First installation shows the current release. Later updates show every retained
release newer than the last seen version. /jmo changes reopens the last update's notes.
Downgrades do not reduce the last-seen version or replay automatic popups.

For step-by-step manual upload and GitHub Actions setup, see UPLOAD-INSTRUCTIONS.txt.
The .github/workflows/check.yml workflow tests main/PR changes without publishing.
The .github/workflows/release.yml workflow publishes pushes to publish or version tags.
Both publishing triggers require the user's explicit release confirmation first.
Set the CURSEFORGE_API_TOKEN GitHub secret and CF_PROJECT_ID repository variable first.
The publisher can resolve the supported game-version ID automatically from CurseForge.
