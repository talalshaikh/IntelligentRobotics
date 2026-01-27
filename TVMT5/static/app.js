const API_BASE = '';
let currentTradeId = null;

// DOM Elements
const dropZone = document.getElementById('drop-zone');
const fileInput = document.getElementById('file-input');
const confirmationSection = document.getElementById('confirmation-section');
const statusEl = document.getElementById('status');
const tradesBody = document.getElementById('trades-body');

// Initialize
document.addEventListener('DOMContentLoaded', () => {
    setupDropZone();
    setupConfirmation();
    loadTrades();
    checkAccountStatus();

    // Poll for updates
    setInterval(loadTrades, 5000);
    setInterval(checkAccountStatus, 5000);
});

function setupDropZone() {
    dropZone.addEventListener('click', () => fileInput.click());

    dropZone.addEventListener('dragover', (e) => {
        e.preventDefault();
        dropZone.classList.add('dragover');
    });

    dropZone.addEventListener('dragleave', () => {
        dropZone.classList.remove('dragover');
    });

    dropZone.addEventListener('drop', (e) => {
        e.preventDefault();
        dropZone.classList.remove('dragover');
        const file = e.dataTransfer.files[0];
        if (file && file.type.startsWith('image/')) {
            uploadFile(file);
        }
    });

    fileInput.addEventListener('change', () => {
        if (fileInput.files[0]) {
            uploadFile(fileInput.files[0]);
        }
    });
}

async function uploadFile(file) {
    const formData = new FormData();
    formData.append('file', file);

    dropZone.innerHTML = '<p>Parsing screenshot...</p>';

    try {
        const response = await fetch(`${API_BASE}/api/upload`, {
            method: 'POST',
            body: formData
        });

        if (!response.ok) throw new Error('Upload failed');

        const data = await response.json();
        showConfirmation(data);
    } catch (error) {
        alert('Failed to parse screenshot: ' + error.message);
        dropZone.innerHTML = '<p>Drag & drop screenshot here or click to upload</p>';
    }
}

function showConfirmation(data) {
    currentTradeId = data.trade_id;
    const p = data.parsed;

    document.getElementById('conf-instrument').textContent = p.instrument;
    document.getElementById('conf-direction').textContent = p.direction;
    document.getElementById('conf-direction').className = `value direction-${p.direction.toLowerCase()}`;
    document.getElementById('conf-entry').textContent = p.entry_price;
    document.getElementById('conf-sl').textContent = p.stop_loss;
    document.getElementById('conf-sl-pips').textContent = `(${p.sl_pips} pips)`;
    document.getElementById('conf-tp').textContent = p.take_profit;
    document.getElementById('conf-tp-pips').textContent = `(${p.tp_pips} pips)`;
    document.getElementById('conf-rr').textContent = `1:${p.risk_reward}`;
    document.getElementById('conf-lot').value = p.suggested_lot_size;

    confirmationSection.classList.remove('hidden');
    dropZone.innerHTML = '<p>Drag & drop screenshot here or click to upload</p>';
}

function setupConfirmation() {
    document.getElementById('btn-confirm').addEventListener('click', confirmTrade);
    document.getElementById('btn-cancel').addEventListener('click', cancelTrade);
}

async function confirmTrade() {
    const lotSize = document.getElementById('conf-lot').value;
    const mode = document.getElementById('conf-mode').value;

    try {
        const response = await fetch(`${API_BASE}/api/trades/${currentTradeId}/confirm`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                lot_size: parseFloat(lotSize),
                execution_mode: mode
            })
        });

        if (!response.ok) throw new Error('Confirm failed');

        confirmationSection.classList.add('hidden');
        currentTradeId = null;
        loadTrades();
    } catch (error) {
        alert('Failed to confirm trade: ' + error.message);
    }
}

async function cancelTrade() {
    if (!currentTradeId) {
        confirmationSection.classList.add('hidden');
        return;
    }

    try {
        await fetch(`${API_BASE}/api/trades/${currentTradeId}/cancel`, {
            method: 'POST'
        });
    } catch (error) {
        console.error('Cancel failed:', error);
    }

    confirmationSection.classList.add('hidden');
    currentTradeId = null;
    loadTrades();
}

async function loadTrades() {
    try {
        const response = await fetch(`${API_BASE}/api/trades`);
        const trades = await response.json();

        tradesBody.innerHTML = trades.map(t => `
            <tr>
                <td>${new Date(t.created_at).toLocaleString()}</td>
                <td>${t.instrument}</td>
                <td class="direction-${t.direction.toLowerCase()}">${t.direction}</td>
                <td>${t.entry_price}</td>
                <td>${t.stop_loss}</td>
                <td>${t.take_profit}</td>
                <td>${t.lot_size}</td>
                <td class="status-${t.status}">${formatStatus(t.status)}</td>
                <td>${t.profit_loss ? (t.profit_loss > 0 ? '+' : '') + t.profit_loss : '-'}</td>
            </tr>
        `).join('');
    } catch (error) {
        console.error('Failed to load trades:', error);
    }
}

function formatStatus(status) {
    return status.replace(/_/g, ' ').replace(/\b\w/g, c => c.toUpperCase());
}

async function checkAccountStatus() {
    try {
        const response = await fetch(`${API_BASE}/api/account`);
        const account = await response.json();

        if (account.is_online) {
            statusEl.textContent = `MT5: $${parseFloat(account.balance).toFixed(2)}`;
            statusEl.className = 'status online';
        } else {
            statusEl.textContent = 'MT5: Offline';
            statusEl.className = 'status offline';
        }
    } catch (error) {
        statusEl.textContent = 'MT5: Offline';
        statusEl.className = 'status offline';
    }
}
