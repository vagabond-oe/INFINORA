/* =========================================================================
   KOA HOUSE PORTAL - renders the pages opened from the Profile menu.
   Content lives in portal-data.js. script.js calls KOAPortal.mount().
   ========================================================================= */
(() => {
    'use strict';
    const D = window.KOA_DATA;
    const $ = (s, r = document) => r.querySelector(s);
    const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));
    const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    // Indian rupees with lakh/crore grouping, e.g. ₹18,00,000
    const money = (n) => { const v = Math.abs(Number(n) || 0); return (n < 0 ? '−' : '') + '₹' + v.toLocaleString('en-IN', { minimumFractionDigits: Number.isInteger(v) ? 0 : 2, maximumFractionDigits: 2 }); };
    const num = (v) => { const n = parseFloat(v); return Number.isFinite(n) ? n : 0; };

    let ctx = { profile: null, sb: null, houses: [] };
    let cleanup = null;

    /* ---------- shared accounting ---------- */
    function houseStats() {
        const b = D.bank;
        return ctx.houses.map((h) => {
            const lots = D.ledger.filter((l) => l.house === h.name && l.status === 'Sold');
            const spent = lots.reduce((s, l) => s + l.hammer, 0);
            const loan = b.loans[h.name] || 0;
            const loanInterest = loan * b.borrowRatePct / 100;
            const purchaseInterest = spent * b.purchaseRatePct / 100;
            const balance = b.openingPurse + loan - spent - loanInterest - purchaseInterest;
            return { name: h.name, lots, spent, loan, loanInterest, purchaseInterest, balance, minus: balance < 0 ? -balance : 0 };
        });
    }

    const panel = (inner, cls = '') => `<div class="p-glass ${cls}">${inner}</div>`;
    const table = (head, rows, foot = '') => `<div class="tbl-wrap"><table class="p-table"><thead><tr>${head.map((h) => `<th>${h}</th>`).join('')}</tr></thead><tbody>${rows}</tbody>${foot ? `<tfoot>${foot}</tfoot>` : ''}</table></div>`;

    /* ================= PAGES ================= */
    const PAGES = {};

    /* ---- Face cards ---- */
    PAGES['face-cards'] = {
        title: 'Face Cards', eyebrow: 'CHARACTERS OF YOUR HOUSE',
        render: () => `<p class="p-lead">${esc(D.faceCards.intro)}</p>
            <div class="face-grid">${D.faceCards.faces.map((f) => `
                <article class="face-card">
                    <div class="face-portrait">${f.image ? `<img src="${esc(f.image)}" alt="${esc(f.name)}">` : `<span>${esc(f.glyph)}</span>`}</div>
                    <div class="face-body"><span class="p-tag">${esc(f.title)}</span><h3>${esc(f.name)}</h3><p>${esc(f.description)}</p></div>
                </article>`).join('')}</div>`
    };

    /* ---- Rules ---- */
    PAGES.rules = {
        title: 'Rules of the Kingdom', eyebrow: 'THE LAW OF ARITHMOS',
        render: () => `<ol class="rule-list">${D.rules.map((r, i) => `<li class="p-glass"><span class="rule-num">${i + 1}</span><div><h3>${esc(r.title)}</h3><p>${esc(r.text)}</p></div></li>`).join('')}</ol>`
    };

    /* ---- Royal Bank ---- */
    PAGES['royal-bank'] = {
        title: 'Royal Bank', eyebrow: 'TREASURY & ACCOUNTS', bg: () => D.bank.image,
        render: () => {
            const me = houseStats().find((s) => s.name === ctx.profile.house) || { lots: [], spent: 0, loan: 0, loanInterest: 0, purchaseInterest: 0, balance: D.bank.openingPurse, minus: 0 };
            const b = D.bank;
            const rows = me.lots.map((l) => `<tr><td>${l.lot}</td><td>Round ${l.round}</td><td>${esc(l.item)}</td><td>${money(l.hammer)}</td><td>${b.purchaseRatePct}%</td><td>${money(l.hammer * b.purchaseRatePct / 100)}</td><td>${money(l.hammer * (1 + b.purchaseRatePct / 100))}</td></tr>`).join('')
                || '<tr><td colspan="7" class="p-empty">No purchases yet for your house.</td></tr>';
            return `
            ${panel(`<h2>History of the Royal Bank</h2><p>${esc(b.history)}</p>`)}
            <div class="p-cols">
                ${panel(`<h2>Your Account - ${esc(ctx.profile.house)}</h2>
                    <dl class="acct">
                        <div><dt>Opening purse</dt><dd>${money(b.openingPurse)}</dd></div>
                        <div><dt>+ Borrowed from Bank</dt><dd>${money(me.loan)}</dd></div>
                        <div><dt>− Auction purchases</dt><dd>${money(me.spent)}</dd></div>
                        <div><dt>− Interest on borrowed (${b.borrowRatePct}%)</dt><dd>${money(me.loanInterest)}</dd></div>
                        <div><dt>− Interest on purchases (${b.purchaseRatePct}%)</dt><dd>${money(me.purchaseInterest)}</dd></div>
                        <div class="acct-total ${me.balance < 0 ? 'neg' : ''}"><dt>= Balance</dt><dd>${money(me.balance)}</dd></div>
                    </dl>
                    <p class="p-note">Sample figures until real auction data is entered.</p>`)}
                ${panel(`<h2>Borrow Money Calculator</h2>
                    <div class="calc">
                        <label>Amount to borrow (₹)<input type="number" id="cbAmt" min="0" value="1000000"></label>
                        <label>Interest % per round<input type="number" id="cbRate" min="0" step="0.5" value="${b.borrowRatePct}"></label>
                        <label>Rounds<input type="number" id="cbRounds" min="1" max="3" value="1"></label>
                        <label>Interest type<select id="cbType"><option value="simple">Simple</option><option value="compound">Compound</option></select></label>
                    </div>
                    <dl class="acct" id="cbOut"></dl>`)}
            </div>
            ${panel(`<h2>Auction Purchases &amp; Interest - ${esc(ctx.profile.house)}</h2>` +
                table(['Lot', 'Round', 'Item', 'Bid Money', 'Interest %', 'Interest', 'Total to Pay'], rows,
                    `<tr><td colspan="3">Total</td><td>${money(me.spent)}</td><td>${b.purchaseRatePct}%</td><td>${money(me.purchaseInterest)}</td><td>${money(me.spent + me.purchaseInterest)}</td></tr>`))}`;
        },
        after: (root) => {
            const out = $('#cbOut', root);
            const calc = () => {
                const p = num($('#cbAmt', root).value), r = num($('#cbRate', root).value) / 100;
                const n = Math.max(1, Math.round(num($('#cbRounds', root).value)));
                const total = $('#cbType', root).value === 'compound' ? p * Math.pow(1 + r, n) : p * (1 + r * n);
                out.innerHTML = `<div><dt>Principal</dt><dd>${money(p)}</dd></div><div><dt>Interest</dt><dd>${money(total - p)}</dd></div><div class="acct-total"><dt>To repay</dt><dd>${money(total)}</dd></div>`;
            };
            $$('.calc input, .calc select', root).forEach((el) => el.addEventListener('input', calc));
            calc();
        }
    };

    /* ---- History ---- */
    PAGES.history = {
        title: 'History of the Kingdom', eyebrow: 'KINGDOM & GAME', bg: () => D.history.image,
        render: () => `<div class="timeline">${D.history.chapters.map((c, i) => `<article class="p-glass"><span class="p-tag">Chapter ${i + 1}</span><h3>${esc(c.title)}</h3><p>${esc(c.text)}</p></article>`).join('')}</div>`
    };

    /* ---- Questions ---- */
    PAGES.questions = {
        title: 'Questions', eyebrow: '20 QUESTIONS',
        render: () => `<div class="q-list">${D.questions.map((q, i) => `
            <details class="p-glass q-item"><summary><span class="q-no">${i + 1}</span>${q.q ? esc(q.q) : '<em>Question to be provided</em>'}</summary>
            <p>${q.a ? esc(q.a) : 'Answer / instructions will appear here.'}</p></details>`).join('')}</div>`
    };

    /* ---- Powers ---- */
    PAGES.powers = {
        title: 'Powers', eyebrow: `${D.powers.length} POWERS OF ARITHMOS`,
        render: () => `<input type="search" class="p-search" id="powerSearch" placeholder="Search powers…" aria-label="Search powers">
            <div class="power-grid" id="powerGrid">${D.powers.map((p, i) => `
            <article class="power-card p-glass" data-text="${esc((p.name + ' ' + p.details + ' ' + p.use).toLowerCase())}">
                <span class="power-no">${String(i + 1).padStart(2, '0')}</span><h3>${esc(p.name)}</h3>
                <p>${esc(p.details)}</p><p class="power-use"><strong>How to use:</strong> ${esc(p.use)}</p></article>`).join('')}</div>`,
        after: (root) => $('#powerSearch', root).addEventListener('input', (e) => {
            const q = e.target.value.trim().toLowerCase();
            $$('.power-card', root).forEach((c) => { c.hidden = q && !c.dataset.text.includes(q); });
        })
    };

    /* ---- Bid & Score ---- */
    const WINDOW_MS = () => (D.unlock.windowMinutes || 5) * 60 * 1000;
    const sciById = (id) => D.scientists.find((x) => x.id === id) || D.scientists[0];

    function standingsHtml() {
        const stats = houseStats().sort((a, b) => b.balance - a.balance);
        const mine = ctx.profile.house;
        const srows = stats.map((s, i) => `<tr class="${s.name === mine ? 'me' : ''}"><td>${i + 1}</td><td>${esc(s.name)}</td>
            <td class="left">${s.lots.length ? s.lots.map((l) => `<span class="chip-sm">${esc(l.item)}</span>`).join('') : '—'}</td>
            <td>${s.lots.length}</td><td>${money(D.bank.openingPurse)}</td><td>${money(s.loan)}</td><td>${money(s.spent)}</td><td>${money(s.loanInterest + s.purchaseInterest)}</td>
            <td class="${s.balance < 0 ? 'neg' : 'pos'}">${money(s.balance)}</td><td class="${s.minus ? 'neg' : ''}">${s.minus ? money(-s.minus) : '—'}</td></tr>`).join('');
        const sold = D.ledger.filter((l) => l.status === 'Sold');
        const total = sold.reduce((s, l) => s + l.hammer, 0);
        const lrows = D.ledger.map((l) => `<tr class="${l.house === mine ? 'me' : ''}"><td>${l.lot}</td><td>${l.round}</td><td class="left">${esc(l.item)}</td><td>${money(l.reserve)}</td><td>${l.hammer ? money(l.hammer) : '—'}</td><td>${l.bids}</td><td>${esc(l.house)}</td><td>${l.hammer ? money(l.hammer) : '—'}</td><td>${l.hammer ? money(l.hammer) : '—'}</td><td><span class="status-pill ${l.status.toLowerCase()}">${esc(l.status)}</span></td></tr>`).join('');
        return panel('<h2>House Standings</h2>' + table(['Rank', 'House', 'Purchase List', 'Lots', 'Opening Purse', 'Borrowed', 'Money Used', 'Interest', 'Balance', 'Minus Money'], srows) +
            '<p class="p-note">Balance = Opening purse + Borrowed − Money used − Interest. Rank is by balance. Sample data until real results are entered.</p>') +
            panel('<h2>Auction Ledger</h2>' + table(['Lot', 'Round', 'Item', 'Reserve Price', 'Hammer Price', 'Bids', 'Buyer (House)', 'Debit (House)', 'Credit (Bank)', 'Status'], lrows,
            `<tr><td colspan="4">Total sales (${sold.length} lots)</td><td>${money(total)}</td><td>${D.ledger.reduce((s, l) => s + l.bids, 0)}</td><td></td><td>${money(total)}</td><td>${money(total)}</td><td></td></tr>`));
    }

    // Decoy table for the locked state: contains NO real figures.
    function lockedDecoyHtml() {
        const row = () => `<tr>${Array.from({ length: 8 }, () => '<td>₹88,88,888</td>').join('')}</tr>`;
        return panel('<h2>House Standings</h2>' + table(['Rank', 'House', 'Lots', 'Opening Purse', 'Borrowed', 'Money Used', 'Balance', 'Minus'], Array.from({ length: 6 }, row).join('')) +
            '<h2 style="margin-top:1.2rem">Auction Ledger</h2>' + table(['Lot', 'Round', 'Item', 'Reserve', 'Hammer', 'Bids', 'Buyer', 'Status'], Array.from({ length: 4 }, row).join('')), 'decoy');
    }

    const lotHtml = (sci) => `
        <div class="lot-photo">${sci.image ? `<img src="${esc(sci.image)}" alt="${esc(sci.name)}">` : '<span>∑</span>'}</div>
        <div class="lot-info">
            <div class="lot-tags"><span class="p-tag">Lot ${esc(sci.lot)}</span><span class="live-dot">LIVE</span></div>
            <h2>${esc(sci.name)}</h2>
            <dl class="sci-facts">
                <div><dt>Year</dt><dd>${esc(sci.year)}</dd></div>
                <div><dt>Field of work</dt><dd>${esc(sci.field)}</dd></div>
                <div><dt>Awards</dt><dd>${esc(sci.awards)}</dd></div>
            </dl>
        </div>`;

    PAGES.scoreboard = {
        title: 'Bid & Score', eyebrow: 'LIVE AUCTION',
        render: () => {
            const live = D.scientists.find((x) => x.status === 'live') || D.scientists[0];
            const me = houseStats().find((s) => s.name === ctx.profile.house);
            const rows = me && me.lots.length ? me.lots.map((l) => `<tr><td>${l.lot}</td><td>Round ${l.round}</td><td class="left">${esc(l.item)}</td><td>${money(l.hammer)}</td></tr>`).join('') : '<tr><td colspan="4" class="p-empty">No purchases yet.</td></tr>';
            const upcoming = D.scientists.filter((x) => x.status === 'upcoming').map((x) => x.name).concat(D.upcomingNames);
            return `
            <section class="p-glass lot-card">
                <div class="lot-main" id="lotMain">${lotHtml(live)}</div>
                <div class="live-board" aria-live="polite">
                    <div class="lb-cell"><span>Base price</span><strong id="lbBase">${money(live.basePrice)}</strong></div>
                    <div class="lb-sep" aria-hidden="true"></div>
                    <div class="lb-cell hot"><span>Bidding price</span><strong id="lbBid">${money(live.basePrice)}</strong><small id="lbLeader">Waiting for the first bid…</small></div>
                </div>
                <section class="bid-controls" aria-label="Place a bid">
                    <h3>Choose your bid increment</h3>
                    <div class="bid-presets">
                        <button type="button" class="btn bid-step" data-increment="500">+ ₹500</button>
                        <button type="button" class="btn bid-step" data-increment="1000">+ ₹1,000</button>
                        <button type="button" class="btn bid-step" data-increment="5000">+ ₹5,000</button>
                        <button type="button" class="btn bid-step" data-increment="10000">+ ₹10,000</button>
                    </div>
                    <label class="custom-bid-label" for="customBidIncrement">Custom increment (above ₹10,000)</label>
                    <input id="customBidIncrement" type="number" min="10001" step="1" inputmode="numeric" placeholder="Enter increment above 10000">
                    <p class="p-note" id="bidPreview">Select an increment to preview your next bid.</p>
                    <button type="button" class="btn bid-submit" id="placeLiveBid" disabled>PLACE BID</button>
                </section>
                <ul class="bid-feed" id="bidFeed"></ul>
                <p class="p-note" id="liveNote"></p>
            </section>
            ${panel(`<h2>House Treasury — ${esc(ctx.profile.house)}</h2><dl class="acct" id="liveWallet"><div><dt>Available balance</dt><dd>Loading…</dd></div><div><dt>Total spent</dt><dd>—</dd></div><div><dt>Scientists purchased</dt><dd>—</dd></div></dl><p class="p-note" id="walletNote">Wallet updates automatically when the Senior Admin awards a scientist.</p>`)}
            ${panel('<h2>Your House Purchases - ' + esc(ctx.profile.house) + '</h2><div id="livePurchases">Loading purchase history…</div>')}
            ${panel('<h2>Upcoming Scientists</h2><div class="upcoming">' + upcoming.map((n) => `<span class="chip-sm big">${esc(n)}</span>`).join('') + '</div>')}
            <section id="standingsGate"></section>`;
        },
        after: (root) => {
            const stops = [mountLive(root), mountGate(root)];
            cleanup = () => stops.forEach((fn) => fn && fn());
        }
    };

    let dashboardSnapshot = null;
    async function loadHouseDashboard() {
        if (!ctx.sb) return null;
        const { data, error } = await ctx.sb.rpc('auction_get_house_dashboard');
        if (error) throw error;
        dashboardSnapshot = data || null;
        return dashboardSnapshot;
    }
    function renderHouseWallet(root, data) {
        const wallet = $('#liveWallet', root), purchases = $('#livePurchases', root);
        if (!wallet || !purchases || !data) return;
        wallet.innerHTML = `<div><dt>Opening purse</dt><dd>${money(data.opening_balance)}</dd></div><div><dt>Available balance</dt><dd>${money(data.balance)}</dd></div><div><dt>Total spent</dt><dd>${money(data.total_spent)}</dd></div><div><dt>Scientists purchased</dt><dd>${Number(data.purchase_count || 0)}</dd></div>`;
        const rows = (data.purchases || []).map((x) => `<tr><td>${esc(x.lot_title)}</td><td>${money(x.amount)}</td><td>${new Date(x.purchased_at).toLocaleString('en-IN')}</td></tr>`).join('');
        purchases.innerHTML = table(['Scientist / Lot', 'Price Paid', 'Awarded At'], rows || '<tr><td colspan="3" class="p-empty">No scientists purchased yet.</td></tr>', `<tr><td>Total</td><td>${money(data.total_spent)}</td><td></td></tr>`);
    }
    function liveStandingsHtml(data) {
        const mine = ctx.profile.house;
        const rows = (data.standings || []).map((h, i) => `<tr class="${h.house === mine ? 'me' : ''}"><td>${i+1}</td><td>${esc(h.house)}</td><td>${Number(h.purchase_count || 0)}</td><td>${money(h.total_spent)}</td><td class="pos">${money(h.balance)}</td></tr>`).join('');
        const ledger = (data.ledger || []).map((x) => `<tr class="${x.house === mine ? 'me' : ''}"><td>${esc(x.lot_title)}</td><td>${esc(x.house)}</td><td>${money(x.amount)}</td><td>${new Date(x.purchased_at).toLocaleString('en-IN')}</td></tr>`).join('');
        return panel('<h2>Live House Standings</h2>' + table(['Rank', 'House', 'Scientists', 'Money Used', 'Balance'], rows || '<tr><td colspan="5" class="p-empty">No awarded scientists yet.</td></tr>')) + panel('<h2>Live Auction Purchase Ledger</h2>' + table(['Scientist', 'Winning House', 'Winning Price', 'Awarded At'], ledger || '<tr><td colspan="4" class="p-empty">No purchases recorded yet.</td></tr>'));
    }

    /* Integrated live auction: uses the same auction_lots / auction_bids ledger as admin console. */
    function mountLive(root) {
        const bidEl = $('#lbBid', root), baseEl = $('#lbBase', root), leadEl = $('#lbLeader', root);
        const feed = $('#bidFeed', root), note = $('#liveNote', root), preview = $('#bidPreview', root);
        const custom = $('#customBidIncrement', root), submit = $('#placeLiveBid', root);
        const presetButtons = $$('.bid-step', root);
        let channel = null, lot = null, highest = 0, leadingHouse = '', selectedIncrement = 0, busy = false;
        let houseName = ctx.profile?.house || '';
        const currentPrice = () => highest || Number(lot?.base_price || 0);
        const minimumNext = () => highest ? highest + Number(lot?.min_increment || 1) : Number(lot?.base_price || 0);
        const setNote = (message, bad = false) => { note.textContent = message; note.classList.toggle('error-note', bad); };
        const refreshPreview = () => {
            const increment = selectedIncrement || Number(custom.value || 0);
            const validCustom = selectedIncrement || (Number.isFinite(increment) && increment > 10000);
            const next = currentPrice() + increment;
            preview.textContent = increment ? `Next bid: ${money(next)} (increment ${money(increment)})` : `Minimum accepted bid: ${money(minimumNext())}. Choose a preset or enter a custom increment above ₹10,000.`;
            submit.disabled = !lot || lot.status !== 'open' || !validCustom || increment <= 0 || busy;
        };
        const renderLot = (row) => {
            lot = row;
            const img = row.image_url ? `<img src="${esc(row.image_url)}" alt="${esc(row.title)}">` : '<span>∑</span>';
            $('#lotMain', root).innerHTML = `<div class="lot-photo">${img}</div><div class="lot-info"><div class="lot-tags"><span class="p-tag">LIVE LOT</span><span class="live-dot">${esc(String(row.status).toUpperCase())}</span></div><h2>${esc(row.title)}</h2><p>${esc(row.description || 'Scientist details will be updated before the live auction.')}</p><dl class="sci-facts"><div><dt>Year / era</dt><dd>${esc(row.scientist_year || 'TBA')}</dd></div><div><dt>Field of work</dt><dd>${esc(row.scientist_field || 'TBA')}</dd></div><div><dt>Awards / discoveries</dt><dd>${esc(row.scientist_awards || 'TBA')}</dd></div></dl></div>`;
            baseEl.textContent = money(Number(row.base_price));
            bidEl.textContent = money(currentPrice());
            leadEl.textContent = leadingHouse ? `Leading: ${leadingHouse}` : (row.status === 'open' ? 'Waiting for the first bid…' : `Auction ${row.status}`);
            refreshPreview();
        };
        const renderBids = (bids) => {
            feed.innerHTML = '';
            bids.slice(0, 8).forEach((b) => {
                const li = document.createElement('li');
                li.innerHTML = `<span>${esc(b.house || 'House')}</span><strong>${money(Number(b.amount))}</strong>`;
                feed.appendChild(li);
            });
            if (bids.length) {
                const top = bids[0]; highest = Number(top.amount); leadingHouse = top.house || '';
                bidEl.textContent = money(highest);
                leadEl.textContent = leadingHouse ? `Leading: ${leadingHouse}` : 'Highest bid';
            } else if (lot) { highest = 0; leadingHouse = ''; bidEl.textContent = money(Number(lot.base_price)); }
            refreshPreview();
        };
        const loadLot = async () => {
            const { data, error } = await ctx.sb.from('auction_lots').select('*').in('status', ['open','paused']).order('updated_at', { ascending: false }).limit(1).maybeSingle();
            if (error) { setNote('Live auction is not connected yet. Ask the administrator to check the auction setup and SQL migrations.', true); submit.disabled = true; return; }
            if (!data) { lot = null; $('#lotMain', root).innerHTML = '<div class="lot-photo"><span>∑</span></div><div class="lot-info"><h2>Awaiting the next scientist</h2><p>The Senior Admin will open the next auction lot.</p></div>'; baseEl.textContent = '—'; bidEl.textContent = '—'; leadEl.textContent = 'No active lot'; feed.innerHTML = ''; setNote('No auction lot is currently open.'); refreshPreview(); return; }
            const changed = lot?.id !== data.id;
            renderLot(data);
            if (changed) { highest = 0; leadingHouse = ''; }
            const { data: bids, error: bidError } = await ctx.sb.from('auction_bids').select('id,house,amount,created_at').eq('lot_id', data.id).order('amount', { ascending: false }).order('created_at', { ascending: true }).limit(30);
            if (bidError) { setNote('Could not load bid history. Check auction_bids permissions.', true); return; }
            renderBids(bids || []);
            setNote(data.status === 'open' ? `You are bidding for ${houseName || ctx.profile?.house || 'your house'}.` : 'Bidding is paused for this scientist.');
        };
        const placeBid = async () => {
            if (!lot || busy) return;
            const increment = selectedIncrement || Number(custom.value || 0);
            if (!selectedIncrement && (!Number.isFinite(increment) || increment <= 10000)) { setNote('Custom increment must be greater than ₹10,000.', true); return; }
            if (lot.status !== 'open') { setNote('Bidding is not open for this scientist.', true); return; }
            const amount = currentPrice() + increment;
            if (amount < minimumNext()) { setNote(`The minimum next bid is ${money(minimumNext())}.`, true); return; }
            if (!window.confirm(`Place a bid of ${money(amount)} for ${houseName || ctx.profile?.house || 'your house'}?`)) return;
            busy = true; submit.disabled = true; setNote('Submitting your bid…');
            const { error } = await ctx.sb.rpc('auction_place_house_bid_increment', { p_lot_id: lot.id, p_increment: increment });
            busy = false; refreshPreview();
            if (error) { setNote(error.message || 'Bid was not accepted. Please refresh and try again.', true); return; }
            setNote(`Bid submitted: ${money(amount)}. All houses will see the update live.`);
            selectedIncrement = 0; custom.value = ''; presetButtons.forEach((b) => b.classList.remove('selected'));
            await loadLot();
        };
        presetButtons.forEach((button) => button.addEventListener('click', () => {
            selectedIncrement = Number(button.dataset.increment); custom.value = '';
            presetButtons.forEach((b) => b.classList.toggle('selected', b === button)); refreshPreview();
        }));
        custom.addEventListener('input', () => { selectedIncrement = 0; presetButtons.forEach((b) => b.classList.remove('selected')); refreshPreview(); });
        submit.addEventListener('click', placeBid);
        if (!ctx.sb) { setNote('Live bidding requires the signed-in Supabase connection. Demo mode does not accept bids.', true); submit.disabled = true; return () => {}; }
        (async () => {
            const { data: assignedHouse } = await ctx.sb.rpc('auction_get_my_house');
            if (assignedHouse) houseName = assignedHouse;
            await loadLot();
            try { renderHouseWallet(root, await loadHouseDashboard()); } catch (e) { const n = $('#walletNote', root); if (n) n.textContent = 'Wallet data is not available yet. Run the Step 6–7 SQL migration.'; }
            channel = ctx.sb.channel('koa-integrated-auction')
                .on('postgres_changes', { event: '*', schema: 'public', table: 'auction_lots' }, async () => { await loadLot(); try { renderHouseWallet(root, await loadHouseDashboard()); } catch (e) {} })
                .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'auction_bids' }, (payload) => {
                    if (lot && payload.new?.lot_id === lot.id) loadLot();
                })
                .on('postgres_changes', { event: '*', schema: 'public', table: 'auction_house_wallets' }, async () => { try { renderHouseWallet(root, await loadHouseDashboard()); } catch (e) {} })
                .on('postgres_changes', { event: '*', schema: 'public', table: 'auction_house_purchases' }, async () => { try { renderHouseWallet(root, await loadHouseDashboard()); } catch (e) {} })
                .subscribe();
        })();
        return () => { if (channel && ctx.sb) ctx.sb.removeChannel(channel); };
    }

    /* standings + ledger: locked until a question is solved. ONE unlock per house for the whole game, visible 5 minutes. */
    function mountGate(root) {
        const box = $('#standingsGate', root), house = ctx.profile.house || '';
        const lsKey = 'koa_unlock_' + house;
        let backend = Boolean(ctx.sb), at = null, offset = 0, tick = 0, asking = false, question = null, loading = true;
        const fmt = (ms) => { const s = Math.max(0, Math.ceil(ms / 1000)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
        const remaining = () => at == null ? 0 : at + WINDOW_MS() - (Date.now() + offset);
        const phase = () => loading ? 'loading' : at == null ? 'locked' : remaining() > 0 ? 'open' : 'used';
        const norm = (v) => String(v).trim().toLowerCase().replace(/[,\s₹]/g, '');
        const unpack = (data) => { const r = Array.isArray(data) ? data[0] : data; return r ? { at: Date.parse(r.unlocked_at), offset: Date.parse(r.server_now) - Date.now() } : null; };
        const noFn = (e) => /function|schema cache|does not exist|could not find/i.test((e && e.message) || '');

        async function load() {
            try {
                if (backend) {
                    const { data, error } = await ctx.sb.rpc('standings_unlock_status');
                    if (!error) { const u = unpack(data); if (u) ({ at, offset } = u); loading = false; return paint(); }
                    if (!noFn(error)) throw error;
                    backend = false;
                }
                const v = Number(localStorage.getItem(lsKey)); if (v) at = v;
            } catch (e) { box.dataset.err = '1'; }
            loading = false; paint();
        }
        async function claim() {
            if (backend) {
                const { data, error } = await ctx.sb.rpc('standings_unlock_claim');
                if (!error) { const u = unpack(data); if (!u) throw new Error('No unlock record returned'); ({ at, offset } = u); return; }
                if (!noFn(error)) throw error;
                backend = false;
            }
            if (!localStorage.getItem(lsKey)) localStorage.setItem(lsKey, String(Date.now()));
            at = Number(localStorage.getItem(lsKey)); offset = 0;
        }
        const newQuestion = () => { const qs = D.unlock.questions; question = qs[Math.floor(Math.random() * qs.length)]; };

        function paint() {
            clearInterval(tick);
            const ph = phase();
            if (ph === 'open') {
                box.innerHTML = `<div class="gate-bar p-glass"><span>🔓 Standings unlocked - this was your house's one-time unlock.</span><strong id="gateTime">${fmt(remaining())}</strong></div><div id="liveStandingsData"><p class="p-note">Loading live standings…</p></div>`;
                if (ctx.sb) ctx.sb.rpc('auction_get_house_dashboard').then(({data,error}) => { const target = $('#liveStandingsData', box); if (!target) return; if (error) target.textContent = 'Live standings are unavailable. Run the Step 6–7 SQL migration.'; else target.innerHTML = liveStandingsHtml(data || {}); }).catch(() => { const target = $('#liveStandingsData', box); if (target) target.textContent = 'Could not load live standings.'; });
                else { const target = $('#liveStandingsData', box); if (target) target.innerHTML = standingsHtml(); }
                tick = setInterval(() => { const r = remaining(); if (r <= 0) paint(); else { const el = $('#gateTime', box); if (el) el.textContent = fmt(r); } }, 1000);
                return;
            }
            let overlay;
            if (ph === 'loading') overlay = '<p>Checking the vault…</p>';
            else if (ph === 'used') overlay = '<div class="lock-ico">🔒</div><h3>Locked</h3><p>Your house has already used its one-time unlock. Standings and the ledger stay hidden for the rest of the game.</p>';
            else if (!asking) overlay = `<div class="lock-ico">🔒</div><h3>Strategy Vault</h3><p>House Standings and the Auction Ledger are hidden. Solve one question to unlock them.</p>
                <p class="warn">⚠ Only <strong>one</strong> unlock is allowed in the whole game, and the tables stay visible for just <strong>${D.unlock.windowMinutes} minutes</strong>.</p>
                <button type="button" class="btn" id="gateStart">Unlock with a question</button>`;
            else overlay = `<div class="lock-ico">🔒</div><h3>Solve to unlock</h3><form id="gateForm" class="gate-form" autocomplete="off"><label>${esc(question.q)}<input id="gateAns" type="text" inputmode="text" required></label>
                <button type="submit" class="btn">Submit answer</button><p class="status" id="gateStatus" role="status" aria-live="polite"></p></form>`;
            box.innerHTML = `<div class="locked-wrap">${lockedDecoyHtml()}<div class="lock-overlay"><div class="lock-card">${overlay}</div></div></div>`;
            const start = $('#gateStart', box); if (start) start.addEventListener('click', () => { asking = true; newQuestion(); paint(); const i = $('#gateAns', box); if (i) i.focus(); });
            const form = $('#gateForm', box);
            if (form) form.addEventListener('submit', async (e) => {
                e.preventDefault();
                const st = $('#gateStatus', box), val = $('#gateAns', box).value;
                if (norm(val) !== norm(question.a)) { newQuestion(); st.textContent = 'Not correct. Here is a new question - try again.'; st.className = 'status error'; $('#gateAns', box).value = ''; $('label', form).firstChild.textContent = question.q; return; }
                st.textContent = 'Correct! Opening the vault…'; st.className = 'status ok';
                try { await claim(); asking = false; paint(); } catch (err) { st.textContent = 'Could not unlock right now. Please try again.'; st.className = 'status error'; }
            });
        }
        paint(); load();
        return () => clearInterval(tick);
    }

    /* ---- Orders ---- */
    PAGES.orders = {
        title: 'Orders', eyebrow: 'REFRESHMENTS',
        render: () => `<section class="p-glass orders-paused" aria-live="polite">
            <div class="orders-paused-mark" aria-hidden="true">⏸</div>
            <p class="eyebrow">ROYAL REFRESHMENT SERVICE</p>
            <h2>Orders Temporarily Paused</h2>
            <p>Refreshment ordering is currently unavailable. The menu and order placement have been disabled for this event.</p>
            <span class="orders-paused-status"><i></i> SERVICE PAUSED</span>
        </section>`,
        after: () => {}
    };

    /* ---- Map ---- */
    PAGES.map = {
        title: 'World Map', eyebrow: 'EXPLORE THE REALMS',
        render: () => `<div class="p-glass map-shell"><div id="koaMap" class="koa-map" role="application" aria-label="Interactive world map"></div></div>
            <p class="p-note">${D.map.markers.length ? '' : 'The kingdom map and its locations will be added here. This is an interactive world map: drag to move, scroll or pinch to zoom.'}</p>`,
        after: (root) => {
            const holder = $('#koaMap', root);
            const fail = () => { holder.innerHTML = '<p class="p-empty" style="padding:2rem">The map could not be loaded. Check your internet connection and reopen this page.</p>'; };
            const start = () => {
                if (!window.L) return fail();
                const map = L.map(holder, { worldCopyJump: true, minZoom: 2 }).setView(D.map.center, D.map.zoom);
                L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', { attribution: '© OpenStreetMap contributors', maxZoom: 18 }).addTo(map);
                D.map.markers.forEach((m) => L.marker([m.lat, m.lng]).addTo(map).bindPopup(`<strong>${esc(m.name)}</strong><br>${esc(m.note || '')}`));
                setTimeout(() => map.invalidateSize(), 150);
                cleanup = () => map.remove();
            };
            if (window.L) return start();
            if (!$('#leafletCss')) { const l = document.createElement('link'); l.id = 'leafletCss'; l.rel = 'stylesheet'; l.href = 'https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.css'; document.head.appendChild(l); }
            const s = document.createElement('script'); s.src = 'https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.js';
            s.onload = start; s.onerror = fail; document.head.appendChild(s);
        }
    };

    /* ---- Chat box ---- */
    PAGES.chat = {
        title: 'Chat Box', eyebrow: 'ALL HOUSES • ALL MEMBERS',
        render: () => `<div class="p-glass chat-shell"><div class="chat-notice" id="chatNotice" hidden></div><div class="chat-log" id="chatLog" aria-live="polite"></div>
            <form class="chat-form" id="chatForm" autocomplete="off"><input type="text" id="chatInput" maxlength="500" placeholder="Message all houses…" aria-label="Message" required><button class="btn" type="submit">Send</button></form></div>`,
        after: async (root) => {
            const log = $('#chatLog', root), notice = $('#chatNotice', root);
            const seen = new Set(); let channel = null, demo = !ctx.sb;
            const nearBottom = () => log.scrollHeight - log.scrollTop - log.clientHeight < 80;
            const add = (m) => {
                if (m.id && seen.has(m.id)) return; if (m.id) seen.add(m.id);
                const stick = nearBottom(), mine = m.username === ctx.profile.username && !m.is_system;
                const el = document.createElement('div');
                el.className = 'msg' + (mine ? ' mine' : '') + (m.is_system ? ' system' : '');
                el.innerHTML = `<div class="msg-meta"><strong>${esc(m.is_system ? 'Royal Herald (System)' : (m.display_name || m.username))}</strong>${m.is_system ? '' : `<span class="chip-sm">${esc(m.house || '')}</span>`}<time>${new Date(m.created_at || Date.now()).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</time></div><p>${esc(m.message)}</p>`;
                log.appendChild(el); if (stick || mine) log.scrollTop = log.scrollHeight;
            };
            const toDemo = (why) => { demo = true; notice.hidden = false; notice.textContent = why; };
            if (!ctx.sb) toDemo('Demo mode: the server is not connected, so messages stay on this screen only.');
            else {
                const { data, error } = await ctx.sb.from('chat_messages').select('*').order('created_at', { ascending: true }).limit(150);
                if (error) toDemo('Demo mode: the chat table is not set up yet. Run portal-setup.sql in Supabase, then reload. Messages stay on this screen only.');
                else {
                    data.forEach(add); log.scrollTop = log.scrollHeight;
                    channel = ctx.sb.channel('koa-chat').on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'chat_messages' }, (p) => add(p.new)).subscribe();
                }
            }
            if (!log.children.length) log.innerHTML = '<p class="p-empty">No messages yet. Say hello to the other houses!</p>';
            $('#chatForm', root).addEventListener('submit', async (e) => {
                e.preventDefault();
                const input = $('#chatInput', root), text = input.value.trim(); if (!text) return;
                const p = ctx.profile;
                if (log.querySelector('.p-empty')) log.innerHTML = '';
                if (demo) { add({ username: p.username, display_name: p.fictional_name, house: p.house, message: text }); input.value = ''; return; }
                input.disabled = true;
                const { data, error } = await ctx.sb.from('chat_messages').insert({ user_id: p.id, username: p.username, display_name: p.fictional_name || p.username, house: p.house, message: text }).select().single();
                input.disabled = false;
                if (error) { notice.hidden = false; notice.textContent = 'Message could not be sent. Please try again.'; return; }
                input.value = ''; input.focus(); add(data);
            });
            cleanup = () => { if (channel && ctx.sb) ctx.sb.removeChannel(channel); };
        }
    };

    /* ================= PUBLIC API ================= */
    window.KOAPortal = {
        has: (name) => Object.prototype.hasOwnProperty.call(PAGES, name),
        setContext(c) { ctx = Object.assign(ctx, c); },
        teardown() { if (cleanup) { try { cleanup(); } catch (e) { /* ignore */ } cleanup = null; } },
        mount(name, els) {
            this.teardown();
            const page = PAGES[name]; if (!page) return;
            els.title.textContent = page.title;
            els.eyebrow.textContent = page.eyebrow || 'THE KINGDOM OF ARITHMOS';
            const bg = page.bg ? page.bg() : '';
            els.screen.style.setProperty('--page-bg', bg ? `url('${bg}')` : 'none');
            els.screen.classList.toggle('has-bg', Boolean(bg));
            els.screen.dataset.page = name;
            els.body.innerHTML = page.render();
            els.screen.scrollTop = 0;
            if (page.after) page.after(els.body);
        }
    };
})();
