extends RefCounted
class_name GoogleTokenProvider
## Contrato do provedor de ID token do Google.
##
## get_id_token() deve resolver com um ID token (JWT) cuja audiência seja
## GlobalEnvironment.GOOGLE_CLIENT_ID, ou "" quando o usuário cancela/fecha
## o fluxo. O token é opaco para o jogo: quem o verifica (assinatura, aud,
## iss, exp e email_verified) é o backend em POST /user/auth/google.
## Implementações concretas (Android/desktop/teste) vivem em infrastructure/.

## Último erro legível do provedor (diagnóstico do plugin/navegador).
## Quando get_id_token() resolve "", o chamador pode exibir isto em vez da
## mensagem genérica de cancelamento — sem isto toda falha do seletor de
## contas se mascara como "cancelado" e some em silêncio na tela de login.
var last_error: String = ""


func get_id_token() -> String:
	push_error("GoogleTokenProvider.get_id_token() deve ser implementado pela subclasse.")
	return ""
