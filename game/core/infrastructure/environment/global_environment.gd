extends Node

const API_BASE_URL = "https://api.letraaletradev.qzz.io"
const WS_BASE_URL = "wss://api.letraaletradev.qzz.io/ws/game"
const CDN_BASE_URL = "https://pub-d49bc6f700bc45ba92fed050669b2690.r2.dev"

# Client ID OAuth usado como audiência (aud) dos ID tokens do Google.
# DEVE ser exatamente o mesmo valor configurado na API (GOOGLE_CLIENT_ID no
# ambiente dela): o verificador do backend rejeita qualquer ID token cuja
# audiência seja outra. No Google Cloud Console este é o client do tipo
# "Web application" — é ele que o plugin Android recebe como serverClientId
# (Credential Manager). O Android Client ID (package + SHA-1) fica só no
# Console e nunca entra no código/APK. NÃO usar para o fluxo loopback de
# desktop: Web Clients exigem redirect_uri cadastrada, então o editor
# DesktopGoogleTokenProvider precisa de um client do tipo "Desktop app".
const GOOGLE_CLIENT_ID = "992131838684-0g78tov19e0rapulrdc0a3qu131g3qmc.apps.googleusercontent.com"
