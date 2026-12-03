(() => {
    'use strict';

    /* =========================================================
       DATA - edit the house names / mottos here.
       They are used on the Houses page, About page and the
       Login/Register "House" dropdown.
       ========================================================= */
    // Crests: houses VI-X reuse house-1..5.svg until you add house-6..10.svg
    const HOUSES = [
        { name: 'House I', motto: 'A flame may fade; our will shall not.', crest: 'assets/house-1.svg', mark: 'I' },
        { name: 'House II', motto: 'Stand as one. Yield to none.', crest: 'assets/house-2.svg', mark: 'II' },
        { name: 'House III', motto: 'Wisdom sees what power cannot.', crest: 'assets/house-3.svg', mark: 'III' },
        { name: 'House IV', motto: 'From patience rises dominion.', crest: 'assets/house-4.svg', mark: 'IV' },
        { name: 'House V', motto: 'Fortune favours the fearless mind.', crest: 'assets/house-5.svg', mark: 'V' },
        { name: 'House VI', motto: 'Order is the highest form of beauty.', crest: 'assets/house-1.svg', mark: 'VI' },
        { name: 'House VII', motto: 'Every proof begins with courage.', crest: 'assets/house-2.svg', mark: 'VII' },
        { name: 'House VIII', motto: 'Count the stars; claim the sky.', crest: 'assets/house-3.svg', mark: 'VIII' },
        { name: 'House IX', motto: 'Silence speaks louder than numbers.', crest: 'assets/house-4.svg', mark: 'IX' },
        { name: 'House X', motto: 'The last bid is the boldest.', crest: 'assets/house-5.svg', mark: 'X' }
    ];
    const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

    const PAGES = ['home', 'about', 'houses', 'events', 'contact', 'login'];
    const TITLES = {
        home: 'Home', about: 'About', houses: 'Houses',
        events: 'Events', contact: 'Contact', login: 'Login'
    };

    /* ---------- Supabase ---------- */
    const cfg = window.ARITHMOS_CONFIG || {};
    const configured = Boolean(
        cfg.SUPABASE_URL && cfg.SUPABASE_ANON_KEY &&
        !cfg.SUPABASE_URL.startsWith('YOUR_') && !cfg.SUPABASE_ANON_KEY.startsWith('YOUR_')
    );
    const sb = configured && window.supabase
        ? window.supabase.createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY)
        : null;
    const AUTH_DOMAIN = cfg.AUTH_DOMAIN || 'arithmos.app';
    const NOT_READY = 'Server not connected yet. Add your keys in config.js.';

    let profile = null; // Current student's profile

    /* ---------- helpers ---------- */
    const $ = (sel, root = document) => root.querySelector(sel);
    const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

    const esc = (str) => String(str).replace(/[&<>"']/g, (c) => (
        { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]
    ));

    function setStatus(el, message, type) {
        el.textContent = message;
        el.className = 'status' + (type ? ' ' + type : '');
    }

    /* =========================================================
       PAGE ROUTER (smooth transitions are done in CSS)
       ========================================================= */
    const header = $('#siteHeader');
    const menuToggle = $('#menuToggle');
    let currentPage = null;

    function closeMenu() {
        header.classList.remove('open');
        menuToggle.setAttribute('aria-expanded', 'false');
    }

    function showPage(id) {
        if (!PAGES.includes(id)) id = 'home';
        if (id === currentPage) return;
        currentPage = id;

        $$('.page').forEach((page) => {
            const isActive = page.id === id;
            page.classList.toggle('active', isActive);
            page.setAttribute('aria-hidden', String(!isActive));
            if ('inert' in page) page.inert = !isActive;
        });

        $$('[data-nav]').forEach((link) => {
            const on = link.dataset.nav === id;
            link.classList.toggle('active', on);
            if (on) link.setAttribute('aria-current', 'page');
            else link.removeAttribute('aria-current');
        });

        const active = $('#' + id);
        if (active) active.scrollTop = 0;

        document.title = (id === 'home' ? '' : TITLES[id] + ' | ') + 'The Kingdom of Arithmos';
        closeMenu();
    }

    window.addEventListener('hashchange', () => showPage(location.hash.slice(1)));

    menuToggle.addEventListener('click', () => {
        const open = header.classList.toggle('open');
        menuToggle.setAttribute('aria-expanded', String(open));
    });

    document.addEventListener('keydown', (e) => { if (e.key === 'Escape') { closeMenu(); if ($('#profileMenu')) { $('#profileMenu').hidden = true; $('#profileToggle').setAttribute('aria-expanded', 'false'); } } });

    // close mobile menu when clicking outside it
    document.addEventListener('click', (e) => {
        if (!header.contains(e.target)) closeMenu();
    });

    // stagger index for entrance animations
    $$('[data-stagger]').forEach((group) => {
        Array.from(group.children).forEach((child, i) => child.style.setProperty('--i', i));
    });

    /* =========================================================
       HOUSES (Houses page, About page chips, dropdowns)
       ========================================================= */
    function renderHouses() {
        $('#houseGrid').innerHTML = HOUSES.map((h, i) => `
            <article class="card house-card" style="--i:${i}" tabindex="0">
                <img class="house-card-crest" src="${h.crest}" alt="${esc(h.name)} crest">
                <span class="house-num">${ROMAN[i] || i + 1}</span>
                <h3>${esc(h.name)}</h3>
                <p>${esc(h.motto)}</p>
            </article>`).join('');

        $('#aboutHouses').innerHTML = HOUSES
            .map((h) => `<span class="chip">${esc(h.name)}</span>`).join('');

        $$('.house-select').forEach((select) => {
            select.innerHTML = '<option value="" disabled selected>Choose your house</option>' +
                HOUSES.map((h) => `<option value="${esc(h.name)}">${esc(h.name)}</option>`).join('');
        });
    }

    /* =========================================================
       LOGIN (accounts are created by the organiser, see admin/)
       ========================================================= */
    const loginLabel = $('#loginLabel');
    const authBox = $('#authBox');
    const welcome = $('#welcome');

    function refreshAuthUI() {
        if (profile) {
            loginLabel.textContent = profile.username;
            $('#studentTopHouse').textContent = profile.house;
            const houseInfo = HOUSES.find((h) => h.name === profile.house);
            if (houseInfo) {
                $('#portalHouseName').textContent = houseInfo.name;
                $('#portalHouseMotto').textContent = houseInfo.motto;
                $('#portalCrest').src = 'assets/dragon-crest.png';
                $('#portalCrest').alt = houseInfo.name + ' heraldic dragon crest';
                $('#studentHomeScreen').style.setProperty('--house-crest', `url('${houseInfo.crest}')`);
                $('#studentHomeScreen').dataset.house = houseInfo.name;
            }
            $('#passwordChangeHint').textContent = profile.must_change_password
                ? 'An administrator has issued a temporary password. Change it now.'
                : 'Your password is private and is never shown to the organiser.';
            // Keep the login route visible while the authenticated house workspace is open.
            showPage('login');
            document.body.classList.add('student-portal-mode');
            welcome.hidden = false;
            authBox.hidden = true;
            showStudentScreen('home');
        } else {
            loginLabel.textContent = 'Login';
            document.body.classList.remove('student-portal-mode');
            welcome.hidden = true;
            authBox.hidden = false;
            $('#profileMenu').hidden = true;
            $('#profileToggle').setAttribute('aria-expanded', 'false');
        }
    }

    function closeProfileMenu() {
        $('#profileMenu').hidden = true;
        $('#profileToggle').setAttribute('aria-expanded', 'false');
    }

    function showStudentScreen(name) {
        const home = name === 'home';
        const settings = name === 'settings';
        if (window.KOAPortal) window.KOAPortal.teardown();
        $('#studentHomeScreen').hidden = !home;
        $('#studentContentScreen').hidden = home || settings;
        $('#studentSettingsScreen').hidden = !settings;
        $$('.student-screen').forEach((el) => el.classList.remove('active'));
        const active = home ? $('#studentHomeScreen') : settings ? $('#studentSettingsScreen') : $('#studentContentScreen');
        active.classList.add('active');
        if (settings) active.scrollTop = 0;
        if (!home && !settings && window.KOAPortal && window.KOAPortal.has(name)) {
            window.KOAPortal.setContext({ profile, sb, houses: HOUSES });
            window.KOAPortal.mount(name, {
                screen: $('#studentContentScreen'),
                title: $('#studentSectionTitle'),
                eyebrow: $('#studentSectionEyebrow'),
                body: $('#studentSectionBody')
            });
        }
        $$('#profileMenu [data-student-screen]').forEach((b) => b.classList.toggle('current', b.dataset.studentScreen === name));
        $('#returnHouseBtn').hidden = home;
        closeProfileMenu();
    }

    $('#profileToggle').addEventListener('click', () => {
        const menu = $('#profileMenu');
        menu.hidden = !menu.hidden;
        $('#profileToggle').setAttribute('aria-expanded', String(!menu.hidden));
    });
    $$('#profileMenu [data-student-screen]').forEach((button) => {
        button.addEventListener('click', () => showStudentScreen(button.dataset.studentScreen));
    });
    $('#returnHouseBtn').addEventListener('click', () => showStudentScreen('home'));
    // close the Profile menu when clicking elsewhere
    document.addEventListener('click', (e) => {
        if (!$('#profileMenu').hidden && !e.target.closest('#profileMenu') && !e.target.closest('#profileToggle')) closeProfileMenu();
    });

    async function loadProfile(userId) {
        // Backward-compatible profile loading: newer columns are optional so older databases still allow login.
        const tries = [
            'id, username, house, is_active, must_change_password, fictional_name',
            'id, username, house, is_active, fictional_name',
            'id, username, house, is_active'
        ];
        let result = null;
        for (const cols of tries) {
            result = await sb.from('profiles').select(cols).eq('id', userId).maybeSingle();
            if (!result.error || !/column|schema cache/i.test(result.error.message || '')) break;
        }
        if (!result || result.error) return null;
        const data = result.data;
        if (data && typeof data.must_change_password === 'undefined') data.must_change_password = false;
        return data;
    }

    $('#loginPanel').addEventListener('submit', async (e) => {
        e.preventDefault();
        const form = e.currentTarget;
        const status = $('#loginStatus');
        const button = $('button[type="submit"]', form);
        const house = form.house.value;
        const username = form.username.value.trim().toLowerCase();
        const password = form.password.value;

        if (!house || !username || !password) {
            return setStatus(status, 'Please fill in house, username and password.', 'error');
        }
        if (!sb) return setStatus(status, NOT_READY, 'error');

        const FAIL = 'Invalid house, username or password.';
        button.disabled = true;
        setStatus(status, 'Opening the gates...');

        try {
            const { data, error } = await sb.auth.signInWithPassword({
                email: `${username}@${AUTH_DOMAIN}`,
                password
            });
            if (error || !data.user) return setStatus(status, FAIL, 'error');

            const found = await loadProfile(data.user.id);
            if (!found || found.is_active === false || found.house !== house) {
                await sb.auth.signOut();
                return setStatus(status, FAIL, 'error');
            }

            profile = found;
            form.reset();
            setStatus(status, '');
            refreshAuthUI();
        } catch (err) {
            setStatus(status, 'Network problem. Please try again.', 'error');
        } finally {
            button.disabled = false;
        }
    });

    $('#passwordChangeForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const form = e.currentTarget;
        const btn = $('#changePasswordBtn');
        const status = $('#passwordChangeStatus');
        const currentPassword = form.elements.currentPassword.value;
        const newPassword = form.elements.newPassword.value;
        const confirmPassword = form.elements.confirmPassword.value;
        if (!sb || !profile) return setStatus(status, 'Please sign in again and retry.', 'error');
        if (newPassword.length < 8) return setStatus(status, 'Use at least 8 characters for the new password.', 'error');
        if (newPassword !== confirmPassword) return setStatus(status, 'The new passwords do not match.', 'error');
        if (newPassword === currentPassword) return setStatus(status, 'Choose a password different from your current password.', 'error');
        btn.disabled = true; setStatus(status, 'Verifying your current password…');
        try {
            const { data: { user }, error: userError } = await sb.auth.getUser();
            if (userError || !user?.email) throw new Error('Your session expired. Please log in again.');
            const { error: verifyError } = await sb.auth.signInWithPassword({ email: user.email, password: currentPassword });
            if (verifyError) throw new Error('Current password is incorrect.');
            const { error: updateError } = await sb.auth.updateUser({ password: newPassword });
            if (updateError) throw updateError;
            const { error: markError } = await sb.functions.invoke('arithmos-password-admin', { body: { action: 'student-confirm-change' } });
            if (markError) throw new Error('Password changed, but the account status could not be updated. Contact the organiser.');
            profile.must_change_password = false;
            form.reset();
            $('#passwordChangeHint').textContent = 'Password updated successfully. Your password remains private.';
            setStatus(status, 'Password changed successfully.', 'ok');
        } catch (err) {
            setStatus(status, err.message || 'Could not change password. Please try again.', 'error');
        } finally { btn.disabled = false; }
    });

    $('#nameChangeForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const form = e.currentTarget;
        const status = $('#nameChangeStatus');
        const btn = $('#changeNameBtn');
        const newName = form.elements.newName.value.trim();
        if (newName.length < 2) return setStatus(status, 'Please enter at least 2 characters.', 'error');
        if (!sb || !profile) return setStatus(status, 'Please sign in again and retry.', 'error');
        btn.disabled = true; setStatus(status, 'Saving your name…');
        try {
            const { error } = await sb.rpc('update_display_name', { new_name: newName });
            if (error) throw error;
            profile.fictional_name = newName;
            form.reset();
            setStatus(status, 'Your name has been updated.', 'ok');
        } catch (err) {
            setStatus(status, /update_display_name|function/i.test(err.message || '') ? 'Name change is not set up yet. Run portal-setup.sql in Supabase.' : 'Could not update your name. Please try again.', 'error');
        } finally { btn.disabled = false; }
    });

    // Logout: sign out and go back to the website home page
    $('#logoutBtn').addEventListener('click', async () => {
        if (window.KOAPortal) window.KOAPortal.teardown();
        if (sb) { try { await sb.auth.signOut(); } catch (err) { /* ignore */ } }
        profile = null;
        refreshAuthUI();
        currentPage = null;
        location.hash = '#home';
        showPage('home');
    });

    if (sb) {
        // keep other tabs / expired sessions in sync (no awaits inside this callback)
        sb.auth.onAuthStateChange((event) => {
            if (event === 'SIGNED_OUT') { profile = null; refreshAuthUI(); }
        });
    }

    /* =========================================================
       CONTACT FORM -> Supabase "messages" table
       ========================================================= */
    $('#contactForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const form = e.currentTarget;
        const status = $('#contactStatus');
        const button = $('button[type="submit"]', form);
        const name = form.elements.name.value.trim();
        const email = form.elements.email.value.trim();
        const message = form.elements.message.value.trim();

        if (!name || !message) return setStatus(status, 'Please enter your name and a message.', 'error');
        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
            return setStatus(status, 'Please enter a valid email address.', 'error');
        }
        if (!sb) return setStatus(status, NOT_READY, 'error');

        button.disabled = true;
        const { error } = await sb.from('messages').insert({ name, email, message });
        button.disabled = false;

        if (error) return setStatus(status, 'Could not send. Please try again.', 'error');
        form.reset();
        setStatus(status, 'Your raven has been sent. Thank you!', 'ok');
    });

    /* =========================================================
       INIT
       ========================================================= */
    async function init() {
        renderHouses();
        showPage(location.hash.slice(1) || 'home');
        refreshAuthUI();

        // restore an existing login after page refresh
        if (sb) {
            try {
                const { data } = await sb.auth.getSession();
                if (data.session) {
                    profile = await loadProfile(data.session.user.id);
                    if (!profile) await sb.auth.signOut();
                    refreshAuthUI();
                }
            } catch (err) { /* stay logged out */ }
        }
    }

    init();
})();