# Shared settings for the build and release scripts.
# The GitHub repo the app checks for updates (owner/name).
HIBI_REPO="${HIBI_REPO:-MaiStudioCO/hibi}"
HIBI_BUNDLE_ID="co.maistudio.hibi"
# The Apple team that signs Hibi. Updates must be signed by this team.
HIBI_TEAM_ID="7XWWL64VJP"
# Keychain profile saved with: xcrun notarytool store-credentials hibi-notary --team-id 7XWWL64VJP
HIBI_NOTARY_PROFILE="${HIBI_NOTARY_PROFILE:-hibi-notary}"
