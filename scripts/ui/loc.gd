extends Node
## Texts (French / English, with the Tunisian card terms kept as they are)
## and the small set of saved preferences.

signal changed

const FILE := "user://settings.cfg"
var lang := "fr"
var player_name := ""
var music := true
var sound := true
var online := true                # last choice between an online and a local table

const TXT := {
	"subtitle": ["Texas Hold'em, seul ou entre amis", "Texas Hold'em, solo or with friends"],
	"stack": ["Jetons de départ", "Starting chips"], "blind": ["Grosse blind", "Big blind"], "rising": ["Blinds croissantes", "Rising blinds"],
	"round": ["Main %d", "Hand %d"], "blinds": ["Blinds %d / %d", "Blinds %d / %d"], "rises": ["hausse dans %d", "up in %d"], "next": ["Main suivante", "Next hand"],
	"fold": ["Se coucher", "Fold"], "do_check": ["Parole", "Check"], "do_call": ["Suivre", "Call"], "do_bet": ["Miser", "Bet"], "do_raise": ["Relancer à", "Raise to"],
	"min": ["Min", "Min"], "half": ["½ pot", "½ pot"], "pot": ["Pot", "Pot"], "allin": ["Tapis", "All-in"], "pot_n": ["Pot %d", "Pot %d"],
	"act_small": ["Petite blind", "Small blind"], "act_big": ["Grosse blind", "Big blind"], "act_fold": ["Couché", "Folded"], "act_check": ["Parole", "Check"], "act_call": ["Suit", "Call"],
	"act_bet": ["Mise", "Bet"], "act_raise": ["Relance", "Raise"], "act_allin": ["Tapis !", "All-in!"], "out": ["Éliminé", "Out"],
	"your_turn": ["À vous de parler", "Your turn"], "runout": ["Tapis ! On dévoile les cartes…", "All-in! Running out the board…"], "wins": ["%s gagne %d", "%s wins %d"],
	"you_out": ["Vous êtes éliminé", "You are out"], "watch": ["Regarder la suite", "Keep watching"], "ev_out": ["%s est éliminé", "%s is out"], "ev_blinds": ["Les blinds montent : %d / %d", "Blinds go up: %d / %d"],
	"err_raise": ["Vous ne pouvez pas relancer", "You cannot raise"], "err_amount": ["Montant non valable", "Invalid amount"],
	"cat0": ["Carte haute : %s", "%s high"], "cat1": ["Paire (%s)", "Pair of %ss"], "cat2": ["Double paire (%s)", "Two pair (%ss)"], "cat3": ["Brelan (%s)", "Three %ss"], "cat4": ["Suite (%s)", "Straight (%s)"],
	"cat5": ["Couleur (%s)", "Flush (%s)"], "cat6": ["Full (%s)", "Full house (%ss)"], "cat7": ["Carré (%s)", "Four %ss"], "cat8": ["Quinte flush (%s)", "Straight flush (%s)"], "royal": ["Quinte flush royale", "Royal flush"],
	"v11": ["Valet", "Jack"], "v12": ["Dame", "Queen"], "v13": ["Roi", "King"], "v14": ["As", "Ace"],
	"v2": ["2", "2"], "v3": ["3", "3"], "v4": ["4", "4"], "v5": ["5", "5"], "v6": ["6", "6"], "v7": ["7", "7"], "v8": ["8", "8"], "v9": ["9", "9"], "v10": ["10", "10"],
	
	"solo": ["Jouer contre l'ordinateur", "Play against the computer"], "host": ["Créer une table", "Host a table"],
	"join": ["Rejoindre une table", "Join a table"], "rules": ["Règles du jeu", "How to play"], "quit": ["Quitter", "Quit"],
	"name": ["Votre nom", "Your name"], "players": ["Joueurs", "Players"], 
	
	
	"start": ["Commencer", "Start"], "back": ["Retour", "Back"], "leave": ["Quitter la table", "Leave table"],
	"table_options": ["Règles de la table", "Table rules"], "address": ["Adresse de l'hôte", "Host address"], "connect": ["Rejoindre", "Join"],
	"lan": ["Tables trouvées sur ce réseau", "Tables found on this network"], "lan_none": ["Recherche en cours…", "Searching…"],
	"lobby": ["Salle d'attente", "Waiting room"], "bot_seat": ["Ordinateur", "Computer"], "wait_host": ["En attente de l'hôte…", "Waiting for the host…"],
	"share": ["Vos amis peuvent rejoindre avec :", "Friends can join with:"], "upnp": ["Ouvrir à Internet (UPnP)", "Open to the Internet (UPnP)"],
	"upnp_wait": ["Ouverture du port sur la box…", "Opening the port on your router…"], "upnp_ok": ["Internet : %s", "Internet: %s"],
	"upnp_fail": ["La box n'a pas ouvert le port. Voir le README pour jouer à distance.", "The router did not open the port. See the README for remote play."],
	"connecting": ["Connexion…", "Connecting…"], "net_fail": ["Connexion impossible.", "Could not connect."], "net_lost": ["Connexion à l'hôte perdue.", "Lost the connection to the host."],
	"net_full": ["La table est complète.", "The table is full."], "net_version": ["Version du jeu différente de celle de l'hôte.", "Your game version differs from the host's."],
	"net_port": ["Impossible d'ouvrir le port %d.", "Could not open port %d."],
	
	"turn_of": ["Au tour de %s", "%s's turn"], 
	
	
	
	
	
	
	
	
	"match_won": ["%s gagne la partie !", "%s wins the match!"], "menu": ["Menu principal", "Main menu"], 
	
	"ev_left": ["%s est parti, l'ordinateur joue à sa place", "%s left, the computer takes over"], "ev_joined": ["%s est revenu", "%s is back"],
	"chat": ["Discussion", "Chat"], "chat_hint": ["Écrire un message…", "Write a message…"],
	"mode_local": ["Local", "Local"], "mode_online": ["En ligne", "Online"],
	"local_note": ["Même Wi-Fi, sans Internet. Application Android et Windows.", "Same Wi-Fi, no Internet needed. Android and Windows apps."],
	"online_note": ["Par Internet, avec un code. Téléphone, Windows et navigateur ensemble.", "Over the Internet, with a code. Phone, Windows and browser together."],
	"online_none": ["Le mode en ligne n'est pas disponible sur cet appareil. Utilisez la version navigateur.", "Online mode is not available on this device. Use the browser version."],
	"room_app": ["Gardez le jeu ouvert à l'écran : c'est lui qui distribue les cartes.", "Keep the game open on screen: it deals the cards."],
	"code_bad": ["Le code du salon a 6 caractères.", "A room code has 6 characters."], "room_hint": ["Code ou lien", "Code or link"],
	"room": ["Code à donner à vos amis :", "Code to give your friends:"], "room_wait": ["Création du salon…", "Creating the room…"], "room_copy": ["Copier le lien d'invitation", "Copy the invitation link"], "room_copied": ["Lien copié", "Link copied"],
	"room_tab": ["Gardez cet onglet visible : c'est lui qui distribue les cartes.", "Keep this tab visible: it deals the cards."], "room_code": ["Code du salon", "Room code"], "room_go": ["Rejoindre le salon %s", "Join room %s"], "room_none": ["Ce salon n'existe pas ou a été fermé.", "That room does not exist or was closed."],
	 "music": ["Musique", "Music"], "sound": ["Sons", "Sounds"], "fullscreen": ["Plein écran", "Full screen"],
	"err_turn": ["Ce n'est pas votre tour", "It is not your turn"], 
	
	
	
	
}

const RULES_FR := """[b]But du jeu[/b]
Texas Hold'em sans limite, avec des jetons fictifs. Prenez tous les jetons de la table pour gagner la partie.

[b]Une main[/b]
1. Chacun reçoit 2 cartes cachées. Les deux joueurs après le donneur (jeton D) misent la petite et la grosse blind.
2. Un tour de mises, puis 3 cartes communes (le flop).
3. Un tour de mises, puis une 4e carte (le turn), encore un tour, puis la 5e (la river) et un dernier tour.
4. La meilleure main de 5 cartes parmi les 7 gagne le pot. À égalité, le pot est partagé.

[b]À votre tour[/b]
• [b]Parole[/b] : ne rien miser, s'il n'y a rien à suivre.
• [b]Suivre[/b] : égaler la mise.   • [b]Relancer[/b] : miser plus, d'au moins la relance précédente.
• [b]Se coucher[/b] : abandonner la main.   • [b]Tapis[/b] : tout miser. Vous ne jouez que la part du pot que vous avez couverte.

[b]Les mains, de la plus forte à la plus faible[/b]
Quinte flush royale (10 à l'as, même couleur) · Quinte flush · Carré · Full (brelan + paire) · Couleur · Suite · Brelan · Double paire · Paire · Carte haute

[b]Raccourcis clavier[/b]
F se coucher, C parole / suivre, R relancer, Entrée discussion, F11 plein écran."""

const RULES_EN := """[b]Goal[/b]
No-limit Texas Hold'em, with play chips. Win every chip on the table to win the match.

[b]A hand[/b]
1. Everyone gets 2 hidden cards. The two players after the dealer (the D button) post the small and big blinds.
2. A betting round, then 3 shared cards (the flop).
3. A betting round, a 4th card (the turn), another round, the 5th card (the river) and a last round.
4. The best 5-card hand out of the 7 wins the pot. Equal hands share it.

[b]On your turn[/b]
• [b]Check[/b]: bet nothing, when there is nothing to call.
• [b]Call[/b]: match the bet.   • [b]Raise[/b]: bet more, by at least the previous raise.
• [b]Fold[/b]: give up the hand.   • [b]All-in[/b]: bet everything. You can only win the part of the pot you have matched.

[b]Hands, strongest first[/b]
Royal flush (10 to ace, same suit) · Straight flush · Four of a kind · Full house (three + two) · Flush · Straight · Three of a kind · Two pair · Pair · High card

[b]Keyboard[/b]
F fold, C check / call, R raise, Enter chat, F11 full screen."""

func _ready() -> void:
	var c := ConfigFile.new()
	lang = "fr" if OS.get_locale_language() in ["fr", "ar"] else "en"
	if c.load(FILE) == OK:
		lang = "en" if c.get_value("ui", "lang", lang) == "en" else "fr"
		player_name = str(c.get_value("ui", "name", ""))
		music = bool(c.get_value("ui", "music", true))
		sound = bool(c.get_value("ui", "sound", true))
		online = bool(c.get_value("ui", "online", true))

func save() -> void:
	var c := ConfigFile.new()
	c.set_value("ui", "lang", lang)
	c.set_value("ui", "name", player_name)
	c.set_value("ui", "music", music)
	c.set_value("ui", "sound", sound)
	c.set_value("ui", "online", online)
	c.save(FILE)
	changed.emit()

func t(key: String) -> String:
	return TXT[key][0 if lang == "fr" else 1] if TXT.has(key) else key

func rules_text() -> String:
	return RULES_FR if lang == "fr" else RULES_EN
