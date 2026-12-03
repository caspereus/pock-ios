//
//  MerchantLexicon.swift
//  Pock
//

import Foundation

/// Maps merchant names and receipt wording onto categories.
/// Phrases match on word boundaries, and the longest phrase wins, so "air asia"
/// reads as transport rather than a water bill.
enum MerchantLexicon {
    static func category(for text: String, type: TransactionType) -> SpendCategory? {
        let haystack = " " + normalize(text) + " "
        guard haystack.count > 2 else { return nil }

        var best: (category: SpendCategory, weight: Int)?
        for (category, phrases) in phrases(for: type) {
            for phrase in phrases where haystack.contains(" " + phrase + " ") {
                let weight = phrase.split(separator: " ").count * 100 + phrase.count
                if weight > (best?.weight ?? 0) {
                    best = (category, weight)
                }
            }
        }
        return best?.category
    }

    static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        let cleaned = folded.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(cleaned).split(separator: " ").joined(separator: " ")
    }

    private static func phrases(for type: TransactionType) -> [SpendCategory: [String]] {
        type == .income ? income : spending
    }

    private static let spending: [SpendCategory: [String]] = [
        .coffee: [
            "coffee", "kopi", "kedai kopi", "ngopi", "cafe", "kafe", "coffee shop",
            "starbucks", "kopi kenangan", "janji jiwa", "fore", "tomoro", "excelso",
            "point coffee", "kopi soe", "flash coffee", "dunkin", "tim hortons",
            "costa coffee", "blue bottle", "luckin", "arabica",
            "latte", "espresso", "cappuccino", "americano", "macchiato", "cold brew",
        ],
        .food: [
            "restaurant", "resto", "restoran", "warung", "warteg", "rumah makan",
            "makan", "makanan", "kantin", "food court", "catering", "bakery", "roti",
            "bakso", "soto", "sate", "nasi", "nasi goreng", "mie", "mie ayam", "ayam",
            "ayam geprek", "geprek", "padang", "seafood", "sushi", "ramen", "dimsum",
            "martabak", "bakmi", "pizza", "burger", "steak", "kebab", "salad",
            "mcdonalds", "mcd", "kfc", "burger king", "wendys", "subway", "hokben",
            "yoshinoya", "solaria", "pizza hut", "dominos", "richeese", "sederhana",
            "gofood", "grabfood", "shopeefood", "dine in", "take away", "eat in",
            "chatime", "mixue", "es teh", "boba", "bubble tea", "juice", "jus",
        ],
        .transport: [
            "grab", "gojek", "gocar", "goride", "grabcar", "grabbike", "maxim",
            "uber", "lyft", "bolt", "taxi", "taksi", "bluebird", "blue bird",
            "transportasi", "angkot", "busway", "transjakarta", "mrt", "lrt", "krl",
            "commuter line", "kereta", "kereta api", "kai", "damri", "shuttle",
            "pertamina", "shell", "spbu", "bensin", "bbm", "pom bensin", "gas station",
            "fuel", "petrol", "parkir", "parking", "tol", "e toll", "etoll", "toll",
            "garuda indonesia", "lion air", "citilink", "air asia", "airasia",
            "batik air", "super air jet", "pesawat", "bandara", "airport", "boarding",
        ],
        .shopping: [
            "indomaret", "alfamart", "alfamidi", "family mart", "famima", "lawson",
            "circle k", "superindo", "hypermart", "transmart", "carrefour", "giant",
            "ranch market", "hero", "grand lucky", "minimarket", "supermarket",
            "tokopedia", "shopee", "lazada", "bukalapak", "blibli", "zalora", "amazon",
            "uniqlo", "zara", "pull bear", "stradivarius", "matahari", "ace hardware",
            "informa", "ikea", "mall", "department store", "toko", "belanja",
            "grocery", "groceries", "sephora", "watsons", "miniso", "decathlon",
        ],
        .bills: [
            "pln", "listrik", "token listrik", "electricity", "pdam", "water bill",
            "internet", "wifi", "indihome", "biznet", "first media", "myrepublic",
            "telkom", "telkomsel", "indosat", "smartfren", "by u", "pulsa",
            "paket data", "bpjs", "asuransi", "insurance", "premi",
            "sewa", "rent", "kontrakan", "iuran", "tagihan", "bill", "invoice",
            "subscription", "langganan", "cicilan", "angsuran", "installment",
        ],
        .entertainment: [
            "netflix", "spotify", "disney", "hbo", "vidio", "viu", "iqiyi", "wetv",
            "youtube premium", "prime video", "apple music", "apple tv",
            "bioskop", "cinema", "cgv", "cinepolis", "karaoke", "konser", "concert",
            "steam", "playstation", "xbox", "nintendo", "mobile legends", "genshin",
            "game", "gaming", "tiket konser",
        ],
        .health: [
            "rs", "rumah sakit", "hospital", "klinik", "clinic", "puskesmas",
            "apotek", "apotik", "pharmacy", "kimia farma", "century", "k24",
            "dokter", "doctor", "dentist", "dokter gigi", "laboratorium", "prodia",
            "vaksin", "vaccine", "obat", "medicine", "vitamin",
            "gym", "fitness", "yoga", "pilates",
        ],
    ]

    private static let income: [SpendCategory: [String]] = [
        .salary: ["gaji", "salary", "payroll", "upah", "penggajian", "take home pay"],
        .freelance: [
            "freelance", "proyek", "project", "klien", "client", "upwork", "fiverr",
            "honor", "honorarium", "kontrak",
        ],
        .bonus: [
            "bonus", "thr", "insentif", "incentive", "komisi", "commission",
            "lembur", "overtime", "tunjangan",
        ],
        .investment: [
            "dividen", "dividend", "bunga", "interest", "saham", "stock", "reksadana",
            "mutual fund", "obligasi", "bond", "deposito", "crypto", "bitcoin", "yield",
        ],
        .gift: ["hadiah", "gift", "angpao", "angpau", "kado", "warisan"],
    ]
}
