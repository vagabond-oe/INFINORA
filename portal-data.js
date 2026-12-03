/* =========================================================================
   KOA PORTAL DATA  -  edit this file to change content of the house pages.
   Everything marked "SAMPLE" is placeholder data until you provide the real
   details (bank history, history text, questions, map, real auction results).
   ========================================================================= */
window.KOA_DATA = {

    /* ---------- FACE CARDS (3 faces, description below each) ---------- */
    faceCards: {
        intro: 'Every house is led by three faces. Know them, and you will know how your house wins.',
        faces: [
            { name: 'The Scholar',   title: 'Face I',   image: '', glyph: '∑',
              description: 'Keeper of numbers. The Scholar values every mathematician, formula and equation before the bidding begins. Placeholder text - replace with the real character description.' },
            { name: 'The Merchant',  title: 'Face II',  image: '', glyph: '$',
              description: 'Master of the purse. The Merchant watches the treasury, the loans and the interest, and knows when to hold coin. Placeholder text - replace with the real character description.' },
            { name: 'The Strategist', title: 'Face III', image: '', glyph: '♞',
              description: 'Reader of rivals. The Strategist chooses when to bid, when to bluff and when to play a power. Placeholder text - replace with the real character description.' }
        ]
    },

    /* ---------- RULES (draft - edit to match your final game rules) ---------- */
    rules: [
        { title: 'The Objective', text: 'Lead your house to the throne of reason. The house with the strongest collection and the healthiest treasury at the end of Round 3 wins the kingdom.' },
        { title: 'Houses & Members', text: 'Up to ten houses take part. Each house acts as one team. Only your house members may bid for your house.' },
        { title: 'Starting Purse', text: 'Every house begins with the same opening purse from the Royal Bank. Money may never be traded between houses.' },
        { title: 'The Three Auctions', text: 'Round 1: Mathematicians. Round 2: Formulas & Equations. Round 3: The Final Identity. Each round has its own lots, reserve prices and bidding increments.' },
        { title: 'Bidding', text: 'The host opens each lot at its reserve price. A bid must beat the current bid by at least the stated increment. Going once, going twice, sold: the highest bid at the hammer wins the lot.' },
        { title: 'Royal Bank & Loans', text: 'A house that runs short may borrow from the Royal Bank. Borrowed money carries interest, and purchases carry a purchase interest. A house that ends with a negative balance is scored as "minus money".' },
        { title: 'Powers', text: 'Each house holds power cards. A power must be declared to the host before it is used and can be used only once unless stated otherwise. See the Powers page.' },
        { title: 'Orders', text: 'Every house member receives ₹250 of credit points to order refreshments. Credits cannot be converted into auction money.' },
        { title: 'Scoring', text: 'Final standing is decided by the Scoreboard: lots won, money used, minus money and bonuses from powers.' },
        { title: 'Conduct', text: 'Respect the host and the other houses. Any attempt to cheat, collude outside an Alliance Pact or disturb another house may lead to a penalty.' }
    ],

    /* ---------- ROYAL BANK ---------- */
    bank: {
        image: 'assets/great-hall.jpg',     /* replace with your bank image later */
        history: 'The history of the Royal Bank of Arithmos will be added here. Placeholder text.',
        openingPurse: 10000000,             /* SAMPLE opening purse per house = ₹1,00,00,000 */
        borrowRatePct: 10,                  /* interest % on borrowed money, per round */
        purchaseRatePct: 2,                 /* interest % on purchase money (hammer price) */
        /* SAMPLE money borrowed by each house */
        loans: { 'House I': 2000000, 'House III': 3500000, 'House V': 1000000, 'House VII': 4000000, 'House IX': 1500000 }
    },

    /* ---------- AUCTION LEDGER (SAMPLE - replace with real results) ---------- */
    ledger: [
        { lot: 1,  round: 1, item: 'Thales of Miletus',              house: 'House I',    reserve: 1000000, hammer: 1800000, bids: 6,  status: 'Sold' },
        { lot: 2,  round: 1, item: 'Pythagoras',           house: 'House II',   reserve: 1000000, hammer: 2100000, bids: 8,  status: 'Sold' },
        { lot: 3,  round: 1, item: 'Carl Gauss',           house: 'House III',  reserve: 1500000, hammer: 3200000, bids: 11, status: 'Sold' },
        { lot: 4,  round: 1, item: 'Leonhard Euler',       house: 'House IV',   reserve: 1500000, hammer: 2900000, bids: 9,  status: 'Sold' },
        { lot: 5,  round: 1, item: 'Srinivasa Ramanujan',  house: 'House V',    reserve: 2000000, hammer: 4100000, bids: 12, status: 'Sold' },
        { lot: 6,  round: 1, item: 'Pierre de Fermat',     house: 'House VI',   reserve: 1200000, hammer: 2400000, bids: 7,  status: 'Sold' },
        { lot: 7,  round: 1, item: 'Emmy Noether',         house: 'House VII',  reserve: 1500000, hammer: 3600000, bids: 10, status: 'Sold' },
        { lot: 8,  round: 1, item: 'Archimedes',           house: 'House VIII', reserve: 1200000, hammer: 2000000, bids: 5,  status: 'Sold' },
        { lot: 9,  round: 1, item: 'Ada Lovelace',         house: 'House IX',   reserve: 1000000, hammer: 1900000, bids: 6,  status: 'Sold' },
        { lot: 10, round: 1, item: 'Alan Turing',          house: 'House X',    reserve: 2000000, hammer: 3800000, bids: 9,  status: 'Sold' },
        { lot: 11, round: 2, item: 'Quadratic Formula',    house: 'House III',  reserve: 800000,  hammer: 1500000, bids: 5,  status: 'Sold' },
        { lot: 12, round: 2, item: "Euler's Identity",     house: 'House VII',  reserve: 1200000, hammer: 2600000, bids: 8,  status: 'Sold' },
        { lot: 13, round: 2, item: 'Pythagorean Theorem',  house: 'House I',    reserve: 800000,  hammer: 1300000, bids: 4,  status: 'Sold' },
        { lot: 14, round: 2, item: 'Binomial Theorem',     house: '—',          reserve: 900000,  hammer: 0,   bids: 0,  status: 'Unsold' },
        { lot: 15, round: 3, item: 'Final Identity: Prime',house: 'House V',    reserve: 2500000, hammer: 5200000, bids: 13, status: 'Sold' }
    ],

    /* ---------- BID & SCORE: scientists (all amounts in Indian rupees, INR) ---------- */
    scientists: [
        { id: 'euclid', name: 'Euclid of Alexandria', status: 'live', lot: 1, basePrice: 2000000,
          image: 'assets/scientists/euclid.jpg', year: 'c. 300 BCE',
          field: 'Geometry - author of the Elements, the standard geometry textbook for over 2,000 years.',
          awards: 'Honoured as the "Father of Geometry". (Sample text - edit as you like.)' },
        { id: 'scientist-2', name: 'Scientist 2 - name to be added', status: 'upcoming', lot: 2, basePrice: 2500000,
          image: 'assets/scientists/scientist-2.jpg', year: 'Year to be added',
          field: 'Field of work to be added.', awards: 'Awards to be added.' }
    ],
    /* Names only - shown in the "upcoming" list (scientists above with status 'upcoming' are added automatically) */
    upcomingNames: ['Pythagoras', 'Carl Friedrich Gauss', 'Leonhard Euler', 'Emmy Noether', 'Archimedes', 'Ada Lovelace', 'Alan Turing', 'Pierre de Fermat'],
    /* Demo live feed (used only until the Supabase auction_live table is set up) */
    demoBidSteps: [50000, 100000, 150000, 200000, 250000],

    /* ---------- STANDINGS LOCK: one-time unlock for 5 minutes per house ---------- */
    unlock: {
        windowMinutes: 5,
        questions: [
            { q: 'What is the sum of the first 20 natural numbers?', a: '210' },
            { q: 'What is 15% of ₹8,000? (answer in rupees, digits only)', a: '1200' },
            { q: 'What is the next prime number after 31?', a: '37' },
            { q: 'If x + 7 = 3x - 5, what is x?', a: '6' },
            { q: 'What is the value of 12 × 12 − 44?', a: '100' },
            { q: 'How many sides does a hexagon have?', a: '6' }
        ]
    },

    /* ---------- HISTORY (replace with the real story later) ---------- */
    history: {
        image: 'background.jpeg',           /* replace with the history image later */
        chapters: [
            { title: 'The Founding of Arithmos', text: 'Long ago, beneath a moonlit castle, a single kingdom was built on the pure language of numbers. Placeholder text - the real history will be added here.' },
            { title: 'The Houses Divide', text: 'As the kingdom grew, its great minds formed rival houses, each certain that its way of reasoning was the truest. Placeholder text.' },
            { title: 'The Birth of the Auctions', text: 'To settle which house would rule, the crown declared three great auctions: for mathematicians, for formulas, and for the final identity. Placeholder text.' }
        ]
    },

    /* ---------- QUESTIONS: 20 slots - fill in 'q' and 'a' when you provide them ---------- */
    questions: Array.from({ length: 20 }, (_, i) => ({ q: '', a: '' })),

    /* ---------- POWERS (draft list of 24 - edit freely) ---------- */
    powers: [
        { name: 'Golden Gavel',         details: 'Wins a tie when two houses place the same bid.',                       use: 'Declare before the hammer falls. Works on one lot.' },
        { name: 'Silent Bid',           details: 'Your bid stays hidden until all other houses have bid.',                use: 'Hand your bid privately to the host on one lot.' },
        { name: 'Veto Seal',            details: 'Cancels the current highest bid of a rival on one lot.',               use: 'Declare while the rival bid is standing; the bid reopens.' },
        { name: 'Royal Loan Waiver',    details: 'No interest is charged on your borrowed money for one round.',         use: 'Tell the Royal Bank at the start of a round.' },
        { name: 'Double Down',          details: 'Doubles the scoring value of one item you already own.',               use: 'Name the item to the host before final scoring.' },
        { name: 'Spy Raven',            details: 'Reveals the current purse of one rival house.',                        use: 'Name the house; the Bank tells only you.' },
        { name: 'Price Freeze',         details: 'Fixes the bidding increment of the next lot.',                         use: 'Declare before the lot opens.' },
        { name: 'Swap Scroll',          details: 'Swap one of your items with one of another house if they agree.',      use: 'Both houses confirm to the host after a round.' },
        { name: 'Tax Collector',        details: 'Collect 5% of the hammer price of a rival lot from the Bank.',         use: 'Declare after the hammer falls on that lot.' },
        { name: 'Shield of Reason',     details: 'Protects one item from Swap Scroll and Black Market.',                 use: 'Name the item to the host once.' },
        { name: 'Early Bird',           details: 'You place the first bid on a lot.',                                    use: 'Declare as the lot opens.' },
        { name: 'Last Word',            details: 'You may place one final counter-bid after "going twice".',             use: 'Declare before "sold".' },
        { name: 'Treasure Map',         details: 'Reveals the reserve price of the next lot.',                           use: 'Ask the host before the lot opens.' },
        { name: "Merchant's Discount",  details: 'Take 10% off the hammer price of one purchase.',                       use: 'Declare right after winning the lot.' },
        { name: 'Alliance Pact',        details: 'Two houses combine bids for one lot and split the cost.',              use: 'Both houses agree publicly with the host.' },
        { name: 'Time Warp',            details: 'Adds 30 seconds to the bidding time of a lot.',                        use: 'Declare while bidding is open.' },
        { name: 'Bluff Banner',         details: 'Withdraw one bid without penalty.',                                    use: 'Declare right after the bid you wish to withdraw.' },
        { name: 'Royal Audit',          details: "Ask the Bank to reveal one line of a rival's ledger.",                 use: 'Name the house and the lot number.' },
        { name: 'Debt Relief',          details: 'Reduces your borrowed amount by 10%.',                                 use: 'Tell the Royal Bank between two rounds.' },
        { name: "Mathematician's Insight", details: 'Ask the host one yes/no question about a lot.',                     use: 'Ask before the lot opens.' },
        { name: 'Black Market',         details: 'Buy an unsold lot at its reserve price after the round.',              use: 'Declare to the host once the round closes.' },
        { name: 'Crown Favour',         details: 'Receive a ₹2,00,000 bonus from the Royal Bank.',                             use: 'Claim between two rounds.' },
        { name: 'Sabotage Fog',         details: 'Forces a rival house to bid within 10 seconds on one lot.',            use: 'Name the house while a lot is open.' },
        { name: 'Second Chance',        details: 'Re-enter a lot you had stopped bidding on.',                           use: 'Declare before the hammer falls.' }
    ],

    /* ---------- ORDERS ---------- */
    orders: {
        credits: 250,
        items: [
            { id: 'tea',     name: 'Masala Tea',        price: 10, emoji: '🍵' },
            { id: 'coffee',  name: 'Coffee',            price: 12, emoji: '☕' },
            { id: 'juice',   name: 'Fresh Juice',       price: 18, emoji: '🧃' },
            { id: 'water',   name: 'Water Bottle',      price: 5,  emoji: '💧' },
            { id: 'samosa',  name: 'Samosa (2 pcs)',    price: 15, emoji: '🥟' },
            { id: 'sand',    name: 'Veg Sandwich',      price: 25, emoji: '🥪' },
            { id: 'burger',  name: 'Burger',            price: 35, emoji: '🍔' },
            { id: 'fries',   name: 'French Fries',      price: 25, emoji: '🍟' },
            { id: 'cookie',  name: 'Cookies Pack',      price: 12, emoji: '🍪' },
            { id: 'cake',    name: 'Chocolate Pastry',  price: 30, emoji: '🍰' },
            { id: 'ice',     name: 'Ice Cream',         price: 20, emoji: '🍨' },
            { id: 'meal',    name: 'Lunch Meal Box',    price: 60, emoji: '🍱' }
        ]
    },

    /* ---------- MAP (provide the real interactive map later) ---------- */
    map: {
        center: [20, 0], zoom: 2,
        markers: []   /* e.g. { name: 'Capital of Arithmos', lat: 28.6, lng: 77.2, note: 'Seat of the crown' } */
    }
};
