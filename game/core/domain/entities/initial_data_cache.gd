extends RefCounted
class_name InitialDataCache

# Snapshot completo dos dados iniciais obtidos do servidor (perfil,
# ofertas, inventário e amigos) para consumo offline/instantâneo.
# É cache, não fonte de verdade: sempre que a API responde, o arquivo
# é atualizado (ver InitialDataCacheSerializer/Storage).
# Não inclui token, senha nem qualquer credencial.

var user_id: String = ""
var user: User = null
var offers: Array = []
var inventory: Array = []
var friends: Array = []
var pending: Array = []
var sent: Array = []
var friends_page: int = 0
var friends_total_pages: int = 1
var friends_total_elements: int = 0
var has_profile: bool = false
var has_shop: bool = false
var has_inventory: bool = false
var has_friends: bool = false
var updated_at: int = 0
