// HWU Tutee Manager - Popup Script

// Default templates
const DEFAULT_TEMPLATES = {
  meeting: {
    subject: 'Personal Tutor Meeting Request',
    body: `Dear {first_name},

I hope this email finds you well. As your personal tutor, I would like to schedule a meeting with you to discuss your progress in {programme}.

Please let me know your availability for a meeting in the coming week.

Best regards`
  },
  checkin: {
    subject: 'Academic Progress Check-in',
    body: `Dear {first_name},

I'm reaching out to check in on how you're doing with your studies in {programme}. As your personal tutor, I'm here to support you.

If you have any concerns, questions, or would like to discuss anything, please don't hesitate to reach out or schedule a meeting with me.

Best regards`
  },
  custom: {
    subject: '',
    body: ''
  }
};

// State
let selectedStudents = [];
let emailQueue = [];
let currentEmailIndex = 0;
let isQueueActive = false;

// DOM Elements
const elements = {
  // Tabs
  tabs: document.querySelectorAll('.tab'),
  tabContents: document.querySelectorAll('.tab-content'),

  // Email tab
  emailSelectedCount: document.getElementById('email-selected-count'),
  noSelectionHint: document.getElementById('no-selection-hint'),
  templateSelect: document.getElementById('template-select'),
  emailSubject: document.getElementById('email-subject'),
  emailBody: document.getElementById('email-body'),
  startEmailBtn: document.getElementById('start-email-btn'),
  emailComposer: document.getElementById('email-composer'),
  emailQueue: document.getElementById('email-queue'),
  queueCurrent: document.getElementById('queue-current'),
  queueTotal: document.getElementById('queue-total'),
  queueStatus: document.getElementById('queue-status'),
  queueProgressFill: document.getElementById('queue-progress-fill'),
  currentStudentName: document.getElementById('current-student-name'),
  currentStudentInfo: document.getElementById('current-student-info'),
  nextEmailBtn: document.getElementById('next-email-btn'),
  skipEmailBtn: document.getElementById('skip-email-btn'),
  cancelQueueBtn: document.getElementById('cancel-queue-btn'),
  emailStatus: document.getElementById('email-status'),

  // Export tab
  exportSelectedCount: document.getElementById('export-selected-count'),
  exportSelectedBtn: document.getElementById('export-selected-btn'),
  exportAllBtn: document.getElementById('export-all-btn'),
  exportStatus: document.getElementById('export-status'),

  // Templates tab
  savedTemplates: document.getElementById('saved-templates'),
  loadTemplateBtn: document.getElementById('load-template-btn'),
  deleteTemplateBtn: document.getElementById('delete-template-btn'),
  newTemplateName: document.getElementById('new-template-name'),
  saveTemplateBtn: document.getElementById('save-template-btn'),
  templateStatus: document.getElementById('template-status')
};

// Initialize
document.addEventListener('DOMContentLoaded', async () => {
  await loadSavedTemplates();
  await refreshSelectedStudents();
  setupEventListeners();
});

// Setup event listeners
function setupEventListeners() {
  // Tab switching
  elements.tabs.forEach(tab => {
    tab.addEventListener('click', () => switchTab(tab.dataset.tab));
  });

  // Template selection
  elements.templateSelect.addEventListener('change', (e) => {
    const template = DEFAULT_TEMPLATES[e.target.value];
    if (template) {
      elements.emailSubject.value = template.subject;
      elements.emailBody.value = template.body;
    }
  });

  // Placeholder insertion
  document.querySelectorAll('.placeholder-item').forEach(item => {
    item.addEventListener('click', () => {
      const placeholder = item.dataset.placeholder;
      const textarea = elements.emailBody;
      const start = textarea.selectionStart;
      const end = textarea.selectionEnd;
      const text = textarea.value;
      textarea.value = text.substring(0, start) + placeholder + text.substring(end);
      textarea.focus();
      textarea.selectionStart = textarea.selectionEnd = start + placeholder.length;
    });
  });

  // Start emailing
  elements.startEmailBtn.addEventListener('click', startEmailQueue);

  // Queue controls
  elements.nextEmailBtn.addEventListener('click', () => processNextEmail(false));
  elements.skipEmailBtn.addEventListener('click', () => processNextEmail(true));
  elements.cancelQueueBtn.addEventListener('click', cancelEmailQueue);

  // Export buttons
  elements.exportSelectedBtn.addEventListener('click', () => exportToCSV(true));
  elements.exportAllBtn.addEventListener('click', () => exportToCSV(false));

  // Template management
  elements.loadTemplateBtn.addEventListener('click', loadSelectedTemplate);
  elements.deleteTemplateBtn.addEventListener('click', deleteSelectedTemplate);
  elements.saveTemplateBtn.addEventListener('click', saveCurrentTemplate);

  // Update button state when subject/body changes
  elements.emailSubject.addEventListener('input', updateStartButtonState);
  elements.emailBody.addEventListener('input', updateStartButtonState);
}

// Switch tabs
function switchTab(tabId) {
  elements.tabs.forEach(tab => {
    tab.classList.toggle('active', tab.dataset.tab === tabId);
  });
  elements.tabContents.forEach(content => {
    content.classList.toggle('active', content.id === `tab-${tabId}`);
  });
}

// Refresh selected students from the page
async function refreshSelectedStudents() {
  try {
    const [tab] = await browser.tabs.query({ active: true, currentWindow: true });

    if (!tab.url.includes('myhwu.hw.ac.uk')) {
      showStatus('email', 'error', 'Please navigate to the HWU tutee page.');
      return;
    }

    const results = await browser.tabs.executeScript(tab.id, {
      code: `window.hwuTuteeManager ? window.hwuTuteeManager.getSelectedStudents() : []`
    });

    selectedStudents = results[0] || [];

    // Update counts
    elements.emailSelectedCount.textContent = selectedStudents.length;
    elements.exportSelectedCount.textContent = selectedStudents.length;

    // Update hints
    elements.noSelectionHint.classList.toggle('hidden', selectedStudents.length > 0);

    // Update button states
    updateStartButtonState();
    elements.exportSelectedBtn.disabled = selectedStudents.length === 0;

  } catch (error) {
    console.error('Error refreshing students:', error);
    showStatus('email', 'error', 'Could not load student data. Make sure you\'re on the tutee page.');
  }
}

// Update start button state
function updateStartButtonState() {
  const hasStudents = selectedStudents.length > 0;
  const hasSubject = elements.emailSubject.value.trim() !== '';
  const hasBody = elements.emailBody.value.trim() !== '';
  elements.startEmailBtn.disabled = !hasStudents || !hasSubject || !hasBody;
}

// Start email queue
function startEmailQueue() {
  emailQueue = [...selectedStudents];
  currentEmailIndex = 0;
  isQueueActive = true;

  // Update UI
  elements.emailComposer.classList.add('hidden');
  elements.emailQueue.classList.remove('hidden');
  elements.queueTotal.textContent = emailQueue.length;

  // Process first email
  processCurrentEmail();
}

// Process current email in queue
function processCurrentEmail() {
  if (currentEmailIndex >= emailQueue.length) {
    finishEmailQueue();
    return;
  }

  const student = emailQueue[currentEmailIndex];

  // Update progress
  elements.queueCurrent.textContent = currentEmailIndex + 1;
  const progress = ((currentEmailIndex) / emailQueue.length) * 100;
  elements.queueProgressFill.style.width = `${progress}%`;
  elements.queueStatus.textContent = 'Opening email...';

  // Update current student info
  elements.currentStudentName.textContent = student.fullName;
  const yearMatch = student.yearOfStudy.match(/Year\\?Stage\s*(\d+)/i);
  const year = yearMatch ? `Year ${yearMatch[1]}` : student.yearOfStudy;
  elements.currentStudentInfo.textContent = `${student.programme.split(' - ')[1] || student.programme} - ${year}`;

  // Replace placeholders and create mailto link
  const subject = replacePlaceholders(elements.emailSubject.value, student);
  const body = replacePlaceholders(elements.emailBody.value, student);

  const mailtoLink = `mailto:${student.email}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}`;

  // Open email client
  window.open(mailtoLink);

  elements.queueStatus.textContent = 'Email opened - click Next when sent';
}

// Replace placeholders in text
function replacePlaceholders(text, student) {
  const yearMatch = student.yearOfStudy.match(/Year\\?Stage\s*(\d+)/i);
  const year = yearMatch ? `Year ${yearMatch[1]}` : student.yearOfStudy;

  return text
    .replace(/\{first_name\}/g, student.firstName)
    .replace(/\{full_name\}/g, student.fullName)
    .replace(/\{student_id\}/g, student.studentId)
    .replace(/\{email\}/g, student.email)
    .replace(/\{programme\}/g, student.programme)
    .replace(/\{year\}/g, year);
}

// Process next email
function processNextEmail(skipped) {
  currentEmailIndex++;
  processCurrentEmail();
}

// Cancel email queue
function cancelEmailQueue() {
  isQueueActive = false;
  elements.emailComposer.classList.remove('hidden');
  elements.emailQueue.classList.add('hidden');
  showStatus('email', 'info', `Cancelled. ${currentEmailIndex} of ${emailQueue.length} emails sent.`);
}

// Finish email queue
function finishEmailQueue() {
  isQueueActive = false;
  elements.emailComposer.classList.remove('hidden');
  elements.emailQueue.classList.add('hidden');
  elements.queueProgressFill.style.width = '100%';
  showStatus('email', 'success', `All ${emailQueue.length} emails completed!`);
}

// Export to CSV
async function exportToCSV(selectedOnly) {
  try {
    const [tab] = await browser.tabs.query({ active: true, currentWindow: true });

    const code = selectedOnly
      ? `window.hwuTuteeManager ? window.hwuTuteeManager.getSelectedStudents() : []`
      : `window.hwuTuteeManager ? window.hwuTuteeManager.getAllStudents() : []`;

    const results = await browser.tabs.executeScript(tab.id, { code });
    const students = results[0] || [];

    if (students.length === 0) {
      showStatus('export', 'error', 'No students to export.');
      return;
    }

    // Convert to CSV
    const csv = convertToCSV(students);

    // Download
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const filename = `tutees_${selectedOnly ? 'selected_' : ''}${new Date().toISOString().slice(0, 10)}.csv`;

    await browser.downloads.download({
      url: url,
      filename: filename,
      saveAs: true
    });

    showStatus('export', 'success', `Exported ${students.length} students to CSV!`);

  } catch (error) {
    showStatus('export', 'error', 'Export failed: ' + error.message);
  }
}

// Convert students to CSV
function convertToCSV(students) {
  const headers = [
    'Student ID',
    'Name',
    'Email',
    'Programme',
    'Campus',
    'Year of Study',
    'Mode',
    'Enrolment Status',
    'Role'
  ];

  const escapeCSV = (field) => {
    if (field == null) return '';
    const str = String(field);
    if (str.includes(',') || str.includes('"') || str.includes('\n')) {
      return '"' + str.replace(/"/g, '""') + '"';
    }
    return str;
  };

  const rows = students.map(student => [
    escapeCSV(student.studentId),
    escapeCSV(student.fullName),
    escapeCSV(student.email),
    escapeCSV(student.programme),
    escapeCSV(student.campus),
    escapeCSV(student.yearOfStudy),
    escapeCSV(student.mode),
    escapeCSV(student.enrolmentStatus),
    escapeCSV(student.role)
  ].join(','));

  return headers.join(',') + '\n' + rows.join('\n');
}

// Load saved templates from storage
async function loadSavedTemplates() {
  try {
    const result = await browser.storage.local.get('templates');
    const templates = result.templates || {};

    elements.savedTemplates.innerHTML = '';

    Object.keys(templates).forEach(name => {
      const option = document.createElement('option');
      option.value = name;
      option.textContent = name;
      elements.savedTemplates.appendChild(option);
    });

    // Also add saved templates to the template dropdown
    const templateSelect = elements.templateSelect;
    // Remove any previously added custom templates
    templateSelect.querySelectorAll('option[data-custom]').forEach(opt => opt.remove());

    Object.keys(templates).forEach(name => {
      const option = document.createElement('option');
      option.value = `saved:${name}`;
      option.textContent = `📄 ${name}`;
      option.dataset.custom = 'true';
      templateSelect.appendChild(option);
    });

    // Update template select change handler to include saved templates
    elements.templateSelect.removeEventListener('change', handleTemplateChange);
    elements.templateSelect.addEventListener('change', handleTemplateChange);

  } catch (error) {
    console.error('Error loading templates:', error);
  }
}

// Handle template selection
async function handleTemplateChange(e) {
  const value = e.target.value;

  if (value.startsWith('saved:')) {
    const name = value.substring(6);
    const result = await browser.storage.local.get('templates');
    const templates = result.templates || {};
    const template = templates[name];

    if (template) {
      elements.emailSubject.value = template.subject;
      elements.emailBody.value = template.body;
    }
  } else if (DEFAULT_TEMPLATES[value]) {
    elements.emailSubject.value = DEFAULT_TEMPLATES[value].subject;
    elements.emailBody.value = DEFAULT_TEMPLATES[value].body;
  }

  updateStartButtonState();
}

// Load selected template
async function loadSelectedTemplate() {
  const selected = elements.savedTemplates.value;
  if (!selected) {
    showStatus('template', 'error', 'Please select a template first.');
    return;
  }

  const result = await browser.storage.local.get('templates');
  const templates = result.templates || {};
  const template = templates[selected];

  if (template) {
    elements.emailSubject.value = template.subject;
    elements.emailBody.value = template.body;
    switchTab('email');
    showStatus('template', 'success', `Template "${selected}" loaded.`);
    updateStartButtonState();
  }
}

// Delete selected template
async function deleteSelectedTemplate() {
  const selected = elements.savedTemplates.value;
  if (!selected) {
    showStatus('template', 'error', 'Please select a template first.');
    return;
  }

  if (!confirm(`Delete template "${selected}"?`)) {
    return;
  }

  const result = await browser.storage.local.get('templates');
  const templates = result.templates || {};
  delete templates[selected];

  await browser.storage.local.set({ templates });
  await loadSavedTemplates();

  showStatus('template', 'success', `Template "${selected}" deleted.`);
}

// Save current message as template
async function saveCurrentTemplate() {
  const name = elements.newTemplateName.value.trim();

  if (!name) {
    showStatus('template', 'error', 'Please enter a template name.');
    return;
  }

  const subject = elements.emailSubject.value;
  const body = elements.emailBody.value;

  if (!subject && !body) {
    showStatus('template', 'error', 'Cannot save empty template. Add subject or message first.');
    return;
  }

  const result = await browser.storage.local.get('templates');
  const templates = result.templates || {};

  templates[name] = { subject, body };

  await browser.storage.local.set({ templates });
  await loadSavedTemplates();

  elements.newTemplateName.value = '';
  showStatus('template', 'success', `Template "${name}" saved!`);
}

// Show status message
function showStatus(tab, type, message) {
  const statusEl = {
    email: elements.emailStatus,
    export: elements.exportStatus,
    template: elements.templateStatus
  }[tab];

  if (statusEl) {
    statusEl.textContent = message;
    statusEl.className = `status ${type}`;

    // Auto-hide success messages
    if (type === 'success') {
      setTimeout(() => {
        statusEl.classList.add('hidden');
      }, 3000);
    }
  }
}
