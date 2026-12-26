import Foundation

/// Los personajes que salen en el menú y en el modo «cada hora». Cualquier
/// otro se busca por nombre (`CharacterPicker`).
///
/// Los Pokémon son los sprites de Showdown del repo de PokeAPI; los demás,
/// dibujos de aficionados de la galería pública Petdex (petdex.dev), y los
/// loros, de cultofthepartyparrot.com.
enum CharacterCatalog {
    static let featured: [CharacterLine] = pokemon + dragonBall + naruto + onePiece + jujutsu + kimetsu + anime + memes + movies + games

    static let defaultLine = pokemon[1]

    static func lines(in group: CharacterGroup) -> [CharacterLine] {
        group == .own ? GifLibrary.lines : featured.filter { $0.group == group }
    }

    private static let pokemon = [
        pokemon((1, "Bulbasaur"), (2, "Ivysaur"), (3, "Venusaur")),
        pokemon((4, "Charmander"), (5, "Charmeleon"), (6, "Charizard")),
        pokemon((7, "Squirtle"), (8, "Wartortle"), (9, "Blastoise")),
        pokemon((172, "Pichu"), (25, "Pikachu"), (26, "Raichu")),
        pokemon((92, "Gastly"), (93, "Haunter"), (94, "Gengar")),
        pokemon((63, "Abra"), (64, "Kadabra"), (65, "Alakazam")),
        pokemon((147, "Dratini"), (148, "Dragonair"), (149, "Dragonite")),
        pokemon((129, "Magikarp"), (130, "Gyarados")),
        pokemon((152, "Chikorita"), (153, "Bayleef"), (154, "Meganium")),
        pokemon((155, "Cyndaquil"), (156, "Quilava"), (157, "Typhlosion")),
        pokemon((158, "Totodile"), (159, "Croconaw"), (160, "Feraligatr")),
        pokemon((246, "Larvitar"), (247, "Pupitar"), (248, "Tyranitar")),
        pokemon((252, "Treecko"), (253, "Grovyle"), (254, "Sceptile")),
        pokemon((255, "Torchic"), (256, "Combusken"), (257, "Blaziken")),
        pokemon((258, "Mudkip"), (259, "Marshtomp"), (260, "Swampert")),
        pokemon((280, "Ralts"), (281, "Kirlia"), (282, "Gardevoir")),
        pokemon((374, "Beldum"), (375, "Metang"), (376, "Metagross")),
        pokemon((387, "Turtwig"), (388, "Grotle"), (389, "Torterra")),
        pokemon((390, "Chimchar"), (391, "Monferno"), (392, "Infernape")),
        pokemon((393, "Piplup"), (394, "Prinplup"), (395, "Empoleon")),
        pokemon((443, "Gible"), (444, "Gabite"), (445, "Garchomp")),
        pokemon((447, "Riolu"), (448, "Lucario")),
        pokemon((656, "Froakie"), (657, "Frogadier"), (658, "Greninja")),
        pokemon((722, "Rowlet"), (723, "Dartrix"), (724, "Decidueye")),
        pokemon((906, "Sprigatito"), (907, "Floragato"), (908, "Meowscarada")),
    ]

    private static let dragonBall = [
        petdex(.dragonBall, ("pets/kid-goku-classic-actions-29d8cbb31a8e/sprite.webp", "Goku niño"), ("pets/goku-ea7cf202f838/sprite.webp", "Goku"), ("pets/super-saiyan-goku-d96225090fcf/sprite.webp", "Goku Super Saiyan"), ("community/goku-blue/spritesheet.webp", "Goku Blue")),
        petdex(.dragonBall, ("pets/super-saiyan-4-goku-9039cf66f5f9/sprite.webp", "Goku SSJ4")),
        petdex(.dragonBall, ("pets/goku-rose-7eeda9f1ac30/sprite.webp", "Goku Black")),
        petdex(.dragonBall, ("pets/super-saiyan-vegeta-c7d20f7771da/sprite.webp", "Vegeta")),
        petdex(.dragonBall, ("pets/gohan-9b4ec75bfaa1/sprite.webp", "Gohan")),
        petdex(.dragonBall, ("pets/broly-ca1c20a942d4/sprite.webp", "Broly")),
        petdex(.dragonBall, ("pets/fat-buu-24b7bbafc813/sprite.webp", "Majin Buu"), ("pets/majin-buu-fe4c84804242/sprite.webp", "Kid Buu")),
        petdex(.dragonBall, ("pets/beerus-14ac25674e23/sprite.webp", "Beerus")),
        petdex(.dragonBall, ("pets/master-roshi-5715bf9157bc/sprite.webp", "Maestro Roshi")),
    ]

    private static let naruto = [
        petdex(.naruto, ("community/naruto/spritesheet.webp", "Naruto"), ("pets/naruto-six-paths-0e1ed77d3360/sprite.webp", "Naruto Seis Caminos")),
        petdex(.naruto, ("pets/sasuke-2011f3664bcc/sprite.webp", "Sasuke"), ("pets/sasuke-sharingan-ea9c307cb1df/sprite.webp", "Sasuke Chidori"), ("pets/sasuke-499a64a6b001/sprite.png", "Sasuke Susanoo")),
        petdex(.naruto, ("pets/itachi-6f8bdb66572d/sprite.webp", "Itachi")),
        petdex(.naruto, ("pets/madara-1c708118f34c/sprite.webp", "Madara")),
        petdex(.naruto, ("pets/obito-b12d496a50b6/sprite.webp", "Obito")),
        petdex(.naruto, ("pets/pain-f95428a7e7f4/sprite.webp", "Pain")),
        petdex(.naruto, ("pets/mini-kurama-96dcf803341a/sprite.webp", "Kurama")),
    ]

    private static let onePiece = [
        petdex(.onePiece, ("pets/luffy-0a3b70887f85/sprite.webp", "Luffy"), ("pets/luffy-boundman-58396a82eb18/sprite.webp", "Luffy Gear 4"), ("pets/nika-luffy-c94d61cabea5/sprite.png", "Luffy Gear 5")),
        petdex(.onePiece, ("pets/zoro-9b638067af50/sprite.webp", "Zoro"), ("pets/zoro-king-of-hell-d86bc07b0b68/sprite.webp", "Zoro Rey del Infierno")),
        petdex(.onePiece, ("pets/chopper-7629d144be41/sprite.webp", "Chopper")),
        petdex(.onePiece, ("pets/ace-9ba79e576b71/sprite.webp", "Ace")),
        petdex(.onePiece, ("pets/usopp-one-piece-6ceb73812c8d/sprite.png", "Usopp")),
    ]

    private static let jujutsu = [
        petdex(.jujutsu, ("pets/gojo-866d1afd7f93/sprite.webp", "Gojo")),
        petdex(.jujutsu, ("pets/yuji-itadori-8d89cbf9ad36/sprite.webp", "Itadori"), ("pets/sukuna-11d653cc0c62/sprite.webp", "Sukuna")),
        petdex(.jujutsu, ("pets/megumi-fushiguro-1280f8e90592/sprite.webp", "Megumi")),
        petdex(.jujutsu, ("pets/fushiguro-toji-0eefb0546a46/sprite.webp", "Toji")),
    ]

    private static let kimetsu = [
        petdex(.kimetsu, ("pets/tanjiro-kamado-fd4652f4d844/sprite.webp", "Tanjiro"), ("pets/tanjiro-1d467aa652d3/sprite.webp", "Tanjiro Danza del Fuego")),
        petdex(.kimetsu, ("pets/nezuko-6856df028590/sprite.webp", "Nezuko")),
        petdex(.kimetsu, ("pets/zenitsu-121e52c96193/sprite.webp", "Zenitsu"), ("pets/zenitsu-agatsuma-3b3f8e1cd67a/sprite.webp", "Zenitsu Relámpago")),
        petdex(.kimetsu, ("pets/inosuke-hashibira-20b2109a5643/sprite.webp", "Inosuke")),
        petdex(.kimetsu, ("pets/kyojuro-rengoku-8784ca3fcef8/sprite.webp", "Rengoku")),
        petdex(.kimetsu, ("pets/giyu-tomioka-46aa072bd625/sprite.webp", "Giyu")),
        petdex(.kimetsu, ("pets/akaza-a551de1d9bd8/sprite.webp", "Akaza")),
        petdex(.kimetsu, ("pets/muzan-kibutsuji-e83b64b7dd35/sprite.webp", "Muzan")),
    ]

    private static let anime = [
        petdex(.anime, ("pets/levi-f4c20b54e5d1/sprite.webp", "Levi")),
        petdex(.anime, ("pets/eren-yeager-fe4e3f246179/sprite.webp", "Eren"), ("pets/eren-late-wing-5793c93b5738/sprite.webp", "Eren (final)")),
        petdex(.anime, ("pets/gon-8bb3f4fe2153/sprite.webp", "Gon")),
        petdex(.anime, ("pets/killua-1dbb2a785f72/sprite.webp", "Killua")),
        petdex(.anime, ("pets/hisoka-e96b83a5e0bf/sprite.webp", "Hisoka")),
        petdex(.anime, ("pets/tiny-ichigo-8d58623370ce/sprite.webp", "Ichigo")),
        petdex(.anime, ("pets/ulquiorra-c10d71b9b5b8/sprite.webp", "Ulquiorra")),
        petdex(.anime, ("community/pochita/spritesheet.webp", "Pochita")),
        petdex(.anime, ("pets/power-345a66711c29/sprite.webp", "Power")),
        petdex(.anime, ("pets/guts-berserker-f646339986da/sprite.webp", "Guts")),
        petdex(.anime, ("pets/spike-c77272786e94/sprite.webp", "Spike")),
        petdex(.anime, ("pets/anya-9c8e85765a18/sprite.webp", "Anya")),
        petdex(.anime, ("pets/frieren-1c10db790892/sprite.webp", "Frieren")),
        petdex(.anime, ("pets/jotaro-d81518c99336/sprite.webp", "Jotaro")),
        petdex(.anime, ("pets/dio-7a8c5a1830fc/sprite.webp", "Dio")),
        petdex(.anime, ("pets/giorno-3266aa1ba83b/sprite.webp", "Giorno")),
        petdex(.anime, ("pets/edward-elric-4438a4d62749/sprite.webp", "Edward Elric")),
        petdex(.anime, ("pets/kenshin-d5a6f2466786/sprite.webp", "Kenshin")),
        petdex(.anime, ("pets/rimuru-8e864f516d2b/sprite.webp", "Rimuru")),
        petdex(.anime, ("pets/doraemon-58b12a5012e0/sprite.webp", "Doraemon")),
        petdex(.anime, ("pets/shinchan-154a84d8ff3c/sprite.webp", "Shin-chan")),
        petdex(.anime, ("pets/conan-c28df539ee19/sprite.webp", "Conan")),
        petdex(.anime, ("community/totoro/spritesheet.webp", "Totoro")),
    ]

    private static let memes = [
        petdex(.memes, ("pets/cheems-6cb6c79a4571/sprite.webp", "Cheems")),
        petdex(.memes, ("pets/pepe-8768d8dbdfdd/sprite.webp", "Pepe")),
        petdex(.memes, ("pets/wojak-921ebaeb94f4/sprite.webp", "Wojak")),
        petdex(.memes, ("pets/oiiai-23a48c92c83c/sprite.webp", "Gato OIIA")),
        petdex(.memes, ("pets/bananacat-e33eb2513db6/sprite.webp", "Banana Cat")),
        petdex(.memes, ("pets/67-38be6023602d/sprite.webp", "67")),
        petdex(.memes, ("pets/skibidi-d7ba85980598/sprite.webp", "Skibidi")),
        petdex(.memes, ("pets/cappuccina-80ba9859465d/sprite.webp", "Ballerina Cappuccina")),
        petdex(.memes, ("pets/bombardiro-0e604e6f36cb/sprite.webp", "Bombardiro Crocodilo")),
        petdex(.memes, ("pets/pingu-41618314fa16/sprite.webp", "Pingu")),
        petdex(.memes, ("pets/ninja-doge-30ca64e4d0f8/sprite.webp", "Doge ninja")),
        parrot("parrots/hd/parrot", "Party Parrot"),
        parrot("guests/hd/nyanparrot", "Nyan Parrot"),
        parrot("guests/hd/thisisfineparrot", "This is fine"),
        parrot("guests/hd/trollparrot", "Troll Parrot"),
        parrot("guests/hd/vibepartycat", "Vibing Cat"),
        parrot("guests/hd/partyblobcat", "Blob Cat"),
    ]

    private static let movies = [
        petdex(.movies, ("pets/mini-gandalf-the-grey-5e1f9e5073ab/sprite.webp", "Gandalf")),
        petdex(.movies, ("pets/gollum-c00917c0bb18/sprite.webp", "Gollum")),
        petdex(.movies, ("pets/dobby-ae59692e72ba/sprite.webp", "Dobby")),
        petdex(.movies, ("pets/godzilla-11aded8f5b41/sprite.webp", "Godzilla"), ("pets/godzilla-fire-aeb3b1ec13e4/sprite.webp", "Godzilla atómico")),
        petdex(.movies, ("pets/ghostface-67cb9e80b049/sprite.webp", "Ghostface")),
        petdex(.movies, ("pets/pennywise-9a86c09b05f7/sprite.webp", "Pennywise")),
        petdex(.movies, ("pets/chucky-20f6a62b603a/sprite.webp", "Chucky")),
        petdex(.movies, ("pets/jason-c9c6e490ac00/sprite.webp", "Jason")),
        petdex(.movies, ("pets/wall-e-fa55b7ec9f31/sprite.webp", "WALL·E")),
        petdex(.movies, ("pets/walter-fb6c2392c579/sprite.webp", "Walter White"), ("pets/heisenberg-cook-4d296a3fbe9f/sprite.webp", "Heisenberg")),
        petdex(.movies, ("pets/homelander-dbbb6a60a484/sprite.webp", "Homelander")),
        petdex(.movies, ("pets/neo-3d17874c29d8/sprite.webp", "Neo")),
        petdex(.movies, ("pets/mandalorian-b27fe9c01896/sprite.webp", "Mandalorian")),
        petdex(.movies, ("pets/woody-a3b7366b8e40/sprite.webp", "Woody")),
        petdex(.movies, ("pets/rick-sanchez-e0386392bc21/sprite.webp", "Rick"), ("community/pickle-rick/spritesheet.webp", "Pickle Rick")),
        petdex(.movies, ("pets/spongebob-star-50ec42ff9a4b/sprite.webp", "Bob Esponja")),
        petdex(.movies, ("pets/patrick-star-c5722c274631/sprite.webp", "Patricio")),
    ]

    private static let games = [
        petdex(.games, ("pets/sonic-pixel-c2ff06163ced/sprite.webp", "Sonic")),
        petdex(.games, ("pets/knuckles-d2a0bce88c53/sprite.webp", "Knuckles")),
        petdex(.games, ("pets/kirby-602269bf05c2/sprite.png", "Kirby")),
        petdex(.games, ("pets/crash-bandicoot-caa5f8c95d40/sprite.webp", "Crash")),
        petdex(.games, ("pets/scorpion-6c301a0c6713/sprite.webp", "Scorpion")),
        petdex(.games, ("pets/kratos-greek-36d31ac76781/sprite.webp", "Kratos"), ("pets/kratos-norse-34f25b086def/sprite.webp", "Kratos nórdico")),
        petdex(.games, ("pets/cloud-6b0c6d7077e1/sprite.webp", "Cloud")),
        petdex(.games, ("pets/sephiroth-f10ce6b1980a/sprite.webp", "Sephiroth")),
        petdex(.games, ("pets/minecraft-steve-d49b5fd92cb5/sprite.webp", "Steve")),
        petdex(.games, ("pets/doom-slayer-820c44e0e669/sprite.webp", "Doom Slayer")),
    ]

    private static func pokemon(_ forms: (dex: Int, name: String)...) -> CharacterLine {
        CharacterLine(forms: forms.map { .pokemon($0.dex) }, names: forms.map(\.name), group: .pokemon)
    }

    private static func petdex(_ group: CharacterGroup, _ forms: (path: String, name: String)...) -> CharacterLine {
        CharacterLine(forms: forms.map { .petdex($0.path) }, names: forms.map(\.name), group: group)
    }

    private static func parrot(_ path: String, _ name: String) -> CharacterLine {
        let base = "https://raw.githubusercontent.com/jmhobbs/cultofthepartyparrot.com/HEAD"
        return CharacterLine(forms: [.remote("\(base)/\(path).gif")], names: [name], group: .memes)
    }
}
