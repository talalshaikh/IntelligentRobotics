const API_BASE = '';
let allTrades = [];
let filteredTrades = [];

document.addEventListener('DOMContentLoaded', () => {
    loadTrades();
    checkAccountStatus();
    setInterval(checkAccountStatus, 5000);

    document.getElementById('filter-status').addEventListener('change', applyFilters);
    document.getElementById('filter-instrument').addEventListener('change', applyFilters);
});

async function loadTrades() {
    try {
        const response = await fetch(`${API_BASE}/api/trades`);
        allTrades = await response.json();

        // Populate instrument filter with unique instruments
        const instruments = [...new Set(allTrades.map(t => t.instrument))].sort();
        const instrumentSelect = document.getElementById('filter-instrument');
        const currentValue = instrumentSelect.value;
        instrumentSelect.innerHTML = '<option value="all">All Instruments</option>';
        instruments.forEach(inst => {
            const option = document.createElement('option');
            option.value = inst;
            option.textContent = inst;
            instrumentSelect.appendChild(option);
        });
        instrumentSelect.value = currentValue || 'all';

        updateSummary(allTrades);
        applyFilters();
    } catch (error) {
        console.error('Failed to load trades:', error);
    }
}

function updateSummary(trades) {
    const wins = trades.filter(t => t.status.startsWith('closed_tp')).length;
    const losses = trades.filter(t => t.status.startsWith('closed_sl')).length;
    const totalPnl = trades.reduce((sum, t) => sum + (t.profit_loss || 0), 0);

    document.getElementById('stat-total').textContent = trades.length;
    document.getElementById('stat-wins').textContent = wins;
    document.getElementById('stat-losses').textContent = losses;

    const pnlEl = document.getElementById('stat-pnl');
    pnlEl.textContent = `${totalPnl >= 0 ? '+' : ''}$${totalPnl.toFixed(2)}`;
    pnlEl.style.color = totalPnl >= 0 ? '#00ff88' : '#ff4444';
}

function applyFilters() {
    const statusFilter = document.getElementById('filter-status').value;
    const instrumentFilter = document.getElementById('filter-instrument').value;

    filteredTrades = allTrades.filter(t => {
        // Status filter
        if (statusFilter === 'active') {
            if (!['active', 'breakeven', 'waiting_price', 'pending_execution', 'pending_confirmation'].includes(t.status)) {
                return false;
            }
        } else if (statusFilter === 'closed_won') {
            if (t.status !== 'closed_tp') return false;
        } else if (statusFilter === 'closed_lost') {
            if (t.status !== 'closed_sl') return false;
        }

        // Instrument filter
        if (instrumentFilter !== 'all' && t.instrument !== instrumentFilter) {
            return false;
        }

        return true;
    });

    renderCards(filteredTrades);
}

function renderCards(trades) {
    const container = document.getElementById('journal-cards');

    if (trades.length === 0) {
        container.innerHTML = '<p style="color: #888; text-align: center; padding: 40px;">No trades found.</p>';
        return;
    }

    container.innerHTML = trades.map(t => {
        const dirClass = `direction-${t.direction.toLowerCase()}`;
        const statusClass = `status-${t.status}`;
        const pnlDisplay = t.profit_loss != null
            ? `<div style="font-weight: bold; ${t.profit_loss >= 0 ? 'color: #00ff88;' : 'color: #ff4444;'}">${t.profit_loss >= 0 ? '+' : ''}$${t.profit_loss.toFixed(2)}</div>`
            : '';
        const screenshotIcon = t.screenshot_url
            ? '<span class="screenshot-indicator" title="Has screenshot">&#128247;</span>'
            : '';

        return `
            <div class="journal-card" onclick="showDetail('${t.id}')">
                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px;">
                    <strong>${t.instrument}</strong>
                    <span class="badge ${dirClass}">${t.direction.toUpperCase()}</span>
                </div>
                <div style="font-size: 13px; color: #888; margin-bottom: 4px;">
                    Entry: ${t.entry_price} | SL: ${t.stop_loss} | TP: ${t.take_profit}
                </div>
                <div style="font-size: 13px; color: #888; margin-bottom: 8px;">
                    Lot: ${t.lot_size}
                </div>
                <div style="display: flex; justify-content: space-between; align-items: center;">
                    <span class="badge ${statusClass}">${formatStatus(t.status)}</span>
                    <div style="display: flex; align-items: center; gap: 8px;">
                        ${screenshotIcon}
                        ${pnlDisplay}
                    </div>
                </div>
            </div>
        `;
    }).join('');
}

function showDetail(tradeId) {
    const trade = allTrades.find(t => String(t.id) === String(tradeId));
    if (!trade) return;

    // Title
    document.getElementById('detail-title').textContent = `${trade.instrument} ${trade.direction.toUpperCase()}`;
    document.getElementById('detail-title').className = `direction-${trade.direction.toLowerCase()}`;

    // Screenshot
    const screenshotContainer = document.getElementById('detail-screenshot-container');
    if (trade.screenshot_url) {
        const filename = trade.screenshot_url.split('/').pop();
        screenshotContainer.innerHTML = `<a href="/api/screenshots/${filename}" target="_blank"><img src="/api/screenshots/${filename}" alt="Trade screenshot" style="width: 100%; border-radius: 8px;"></a>`;
    } else {
        screenshotContainer.innerHTML = '<p style="color: #888; text-align: center; padding: 40px;">No screenshot</p>';
    }

    // Price levels
    document.getElementById('detail-entry').textContent = trade.entry_price;
    document.getElementById('detail-sl').textContent = trade.stop_loss;
    document.getElementById('detail-tp').textContent = trade.take_profit;
    document.getElementById('detail-lot').textContent = trade.lot_size;

    // Timeline
    document.getElementById('detail-created').textContent = formatDate(trade.created_at);

    const executedRow = document.getElementById('detail-executed-row');
    if (trade.executed_at) {
        document.getElementById('detail-executed').textContent = formatDate(trade.executed_at);
        executedRow.style.display = '';
    } else {
        executedRow.style.display = 'none';
    }

    const closedRow = document.getElementById('detail-closed-row');
    if (trade.closed_at) {
        document.getElementById('detail-closed').textContent = formatDate(trade.closed_at);
        closedRow.style.display = '';
    } else {
        closedRow.style.display = 'none';
    }

    // Result
    const statusEl = document.getElementById('detail-status');
    statusEl.textContent = formatStatus(trade.status);
    statusEl.className = `status-${trade.status}`;

    const pnlEl = document.getElementById('detail-pnl');
    if (trade.profit_loss != null) {
        pnlEl.textContent = `${trade.profit_loss >= 0 ? '+' : ''}$${trade.profit_loss.toFixed(2)}`;
        pnlEl.style.color = trade.profit_loss >= 0 ? '#00ff88' : '#ff4444';
    } else {
        pnlEl.textContent = '-';
        pnlEl.style.color = '#888';
    }

    document.getElementById('detail-mode').textContent = trade.execution_mode || '-';
    document.getElementById('detail-ticket').textContent = trade.mt5_ticket || '-';

    // GPT-4 Analysis
    const parsedDataEl = document.getElementById('detail-parsed-data');
    if (trade.parsed_data) {
        parsedDataEl.textContent = JSON.stringify(trade.parsed_data, null, 2);
    } else {
        parsedDataEl.textContent = 'No analysis data available.';
    }

    // Toggle views
    document.getElementById('journal-list').classList.add('hidden');
    document.getElementById('journal-detail').classList.remove('hidden');
}

function showList() {
    document.getElementById('journal-detail').classList.add('hidden');
    document.getElementById('journal-list').classList.remove('hidden');
}

function formatStatus(status) {
    return status.replace(/_/g, ' ').replace(/\b\w/g, c => c.toUpperCase());
}

function formatDate(dateStr) {
    if (!dateStr) return '';
    return new Date(dateStr).toLocaleString();
}

async function checkAccountStatus() {
    const statusEl = document.getElementById('status');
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
