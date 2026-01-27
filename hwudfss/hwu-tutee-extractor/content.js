// HWU Tutee Manager - Content Script
// Injects checkboxes and filter controls into the tutee table

(function() {
  'use strict';

  const table = document.querySelector('table.bordertable');
  if (!table) return;

  // Parse all student data from the table
  function parseStudents() {
    const students = [];
    const rows = table.querySelectorAll('tr');

    for (let i = 1; i < rows.length; i++) {
      const row = rows[i];
      const cells = row.querySelectorAll('td.dbdefault');
      if (cells.length >= 9) {
        const fullName = cells[1].textContent.trim().replace(/\s+/g, ' ');
        const nameParts = fullName.split(' ');

        students.push({
          row: row,
          index: i - 1,
          studentId: cells[0].textContent.trim().replace(/\s+/g, ' '),
          fullName: fullName,
          firstName: nameParts[0],
          email: cells[2].textContent.trim().replace(/\s+/g, ' '),
          programme: cells[3].textContent.trim().replace(/\s+/g, ' '),
          campus: cells[4].textContent.trim().replace(/\s+/g, ' '),
          yearOfStudy: cells[5].textContent.trim().replace(/\s+/g, ' '),
          mode: cells[6].textContent.trim().replace(/\s+/g, ' '),
          enrolmentStatus: cells[7].textContent.trim().replace(/\s+/g, ' '),
          role: cells[8].textContent.trim().replace(/\s+/g, ' ')
        });
      }
    }
    return students;
  }

  const students = parseStudents();
  if (students.length === 0) return;

  // Extract unique values for filters
  function getUniqueValues(key) {
    const values = new Set();
    students.forEach(s => {
      let val = s[key];
      // Clean up year of study to just the year part
      if (key === 'yearOfStudy') {
        const match = val.match(/Year\\?Stage\s*(\d+)/i);
        if (match) val = `Year ${match[1]}`;
      }
      values.add(val);
    });
    return Array.from(values).sort();
  }

  // Get simplified year for filtering
  function getYear(student) {
    const match = student.yearOfStudy.match(/Year\\?Stage\s*(\d+)/i);
    return match ? `Year ${match[1]}` : student.yearOfStudy;
  }

  // Create filter controls
  const controlsDiv = document.createElement('div');
  controlsDiv.className = 'hwu-ext-controls';
  controlsDiv.innerHTML = `
    <h3>Tutee Manager</h3>
    <div class="hwu-ext-filters">
      <div class="hwu-ext-filter">
        <label>Programme</label>
        <select id="hwu-filter-programme">
          <option value="">All Programmes</option>
        </select>
      </div>
      <div class="hwu-ext-filter">
        <label>Year of Study</label>
        <select id="hwu-filter-year">
          <option value="">All Years</option>
        </select>
      </div>
      <div class="hwu-ext-filter">
        <label>Enrolment Status</label>
        <select id="hwu-filter-status">
          <option value="">All Statuses</option>
        </select>
      </div>
      <div class="hwu-ext-filter">
        <label>Mode</label>
        <select id="hwu-filter-mode">
          <option value="">All Modes</option>
        </select>
      </div>
    </div>
    <div class="hwu-ext-actions">
      <button class="hwu-ext-btn hwu-ext-btn-primary" id="hwu-select-visible">Select All Visible</button>
      <button class="hwu-ext-btn hwu-ext-btn-secondary" id="hwu-deselect-all">Deselect All</button>
      <button class="hwu-ext-btn hwu-ext-btn-secondary" id="hwu-clear-filters">Clear Filters</button>
      <span class="hwu-ext-count">
        <strong id="hwu-selected-count">0</strong> selected of <strong id="hwu-visible-count">${students.length}</strong> visible (<strong>${students.length}</strong> total)
      </span>
    </div>
  `;

  // Insert controls before the table
  table.parentNode.insertBefore(controlsDiv, table);

  // Populate filter dropdowns
  const programmes = getUniqueValues('programme');
  const years = [...new Set(students.map(s => getYear(s)))].sort();
  const statuses = getUniqueValues('enrolmentStatus');
  const modes = getUniqueValues('mode');

  const progSelect = document.getElementById('hwu-filter-programme');
  programmes.forEach(p => {
    const opt = document.createElement('option');
    opt.value = p;
    // Shorten programme name for display
    const shortName = p.split(' - ')[1] || p;
    opt.textContent = shortName.length > 50 ? shortName.substring(0, 47) + '...' : shortName;
    opt.title = p;
    progSelect.appendChild(opt);
  });

  const yearSelect = document.getElementById('hwu-filter-year');
  years.forEach(y => {
    const opt = document.createElement('option');
    opt.value = y;
    opt.textContent = y;
    yearSelect.appendChild(opt);
  });

  const statusSelect = document.getElementById('hwu-filter-status');
  statuses.forEach(s => {
    const opt = document.createElement('option');
    opt.value = s;
    opt.textContent = s;
    statusSelect.appendChild(opt);
  });

  const modeSelect = document.getElementById('hwu-filter-mode');
  modes.forEach(m => {
    const opt = document.createElement('option');
    opt.value = m;
    opt.textContent = m;
    modeSelect.appendChild(opt);
  });

  // Add checkbox column to header
  const headerRow = table.querySelector('tr');
  const headerCheckboxCell = document.createElement('td');
  headerCheckboxCell.className = 'dbheader hwu-ext-checkbox-cell';
  headerCheckboxCell.innerHTML = '<input type="checkbox" class="hwu-ext-select-all" title="Select all visible">';
  headerRow.insertBefore(headerCheckboxCell, headerRow.firstChild);

  // Add checkboxes to each student row
  students.forEach((student, index) => {
    const cell = document.createElement('td');
    cell.className = 'dbdefault hwu-ext-checkbox-cell';
    cell.innerHTML = `<input type="checkbox" class="hwu-ext-checkbox" data-index="${index}">`;
    student.row.insertBefore(cell, student.row.firstChild);
  });

  // Filter logic
  function applyFilters() {
    const progFilter = progSelect.value;
    const yearFilter = yearSelect.value;
    const statusFilter = statusSelect.value;
    const modeFilter = modeSelect.value;

    let visibleCount = 0;

    students.forEach(student => {
      const matchProg = !progFilter || student.programme === progFilter;
      const matchYear = !yearFilter || getYear(student) === yearFilter;
      const matchStatus = !statusFilter || student.enrolmentStatus === statusFilter;
      const matchMode = !modeFilter || student.mode === modeFilter;

      if (matchProg && matchYear && matchStatus && matchMode) {
        student.row.classList.remove('hwu-ext-filtered-out');
        visibleCount++;
      } else {
        student.row.classList.add('hwu-ext-filtered-out');
      }
    });

    document.getElementById('hwu-visible-count').textContent = visibleCount;
    updateSelectedCount();
  }

  // Selection logic
  function updateSelectedCount() {
    const selected = document.querySelectorAll('.hwu-ext-checkbox:checked');
    document.getElementById('hwu-selected-count').textContent = selected.length;

    // Update header checkbox state
    const visibleCheckboxes = document.querySelectorAll('tr:not(.hwu-ext-filtered-out) .hwu-ext-checkbox');
    const visibleChecked = document.querySelectorAll('tr:not(.hwu-ext-filtered-out) .hwu-ext-checkbox:checked');
    const headerCheckbox = document.querySelector('.hwu-ext-select-all');

    if (visibleCheckboxes.length === 0) {
      headerCheckbox.checked = false;
      headerCheckbox.indeterminate = false;
    } else if (visibleChecked.length === 0) {
      headerCheckbox.checked = false;
      headerCheckbox.indeterminate = false;
    } else if (visibleChecked.length === visibleCheckboxes.length) {
      headerCheckbox.checked = true;
      headerCheckbox.indeterminate = false;
    } else {
      headerCheckbox.checked = false;
      headerCheckbox.indeterminate = true;
    }

    // Highlight selected rows
    students.forEach((student, index) => {
      const checkbox = document.querySelector(`.hwu-ext-checkbox[data-index="${index}"]`);
      if (checkbox && checkbox.checked) {
        student.row.classList.add('hwu-ext-selected');
      } else {
        student.row.classList.remove('hwu-ext-selected');
      }
    });
  }

  // Event listeners
  progSelect.addEventListener('change', applyFilters);
  yearSelect.addEventListener('change', applyFilters);
  statusSelect.addEventListener('change', applyFilters);
  modeSelect.addEventListener('change', applyFilters);

  document.getElementById('hwu-select-visible').addEventListener('click', () => {
    document.querySelectorAll('tr:not(.hwu-ext-filtered-out) .hwu-ext-checkbox').forEach(cb => {
      cb.checked = true;
    });
    updateSelectedCount();
  });

  document.getElementById('hwu-deselect-all').addEventListener('click', () => {
    document.querySelectorAll('.hwu-ext-checkbox').forEach(cb => {
      cb.checked = false;
    });
    updateSelectedCount();
  });

  document.getElementById('hwu-clear-filters').addEventListener('click', () => {
    progSelect.value = '';
    yearSelect.value = '';
    statusSelect.value = '';
    modeSelect.value = '';
    applyFilters();
  });

  document.querySelector('.hwu-ext-select-all').addEventListener('change', function() {
    const checked = this.checked;
    document.querySelectorAll('tr:not(.hwu-ext-filtered-out) .hwu-ext-checkbox').forEach(cb => {
      cb.checked = checked;
    });
    updateSelectedCount();
  });

  // Individual checkbox changes
  table.addEventListener('change', function(e) {
    if (e.target.classList.contains('hwu-ext-checkbox')) {
      updateSelectedCount();
    }
  });

  // Expose functions for popup communication
  window.hwuTuteeManager = {
    getSelectedStudents: function() {
      const selected = [];
      document.querySelectorAll('.hwu-ext-checkbox:checked').forEach(cb => {
        const index = parseInt(cb.dataset.index);
        selected.push(students[index]);
      });
      return selected;
    },
    getAllStudents: function() {
      return students;
    },
    getVisibleStudents: function() {
      return students.filter(s => !s.row.classList.contains('hwu-ext-filtered-out'));
    }
  };

  console.log('HWU Tutee Manager: Loaded successfully with', students.length, 'students');
})();
