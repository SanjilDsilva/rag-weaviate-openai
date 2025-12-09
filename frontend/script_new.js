// Configuration
const API_BASE_URL = 'http://127.0.0.1:8000';

// DOM Elements
const fileInput = document.getElementById('fileInput');
const dropZone = document.getElementById('dropZone');
const fileInfo = document.getElementById('fileInfo');
const fileName = document.getElementById('fileName');
const fileSize = document.getElementById('fileSize');
const uploadBtn = document.getElementById('uploadBtn');
const uploadStatus = document.getElementById('uploadStatus');
const clearDataBtn = document.getElementById('clearDataBtn');
const vectorBackendSelect = document.getElementById('vectorBackendSelect');
const llmBackendSelect = document.getElementById('llmBackendSelect');
const queryInput = document.getElementById('queryInput');
const queryBtn = document.getElementById('queryBtn');
const loadingSpinner = document.getElementById('loadingSpinner');
const answerSection = document.getElementById('answerSection');
const answerText = document.getElementById('answerText');
const chunksContainer = document.getElementById('chunksContainer');
const docCount = document.getElementById('docCount');
const chunkCount = document.getElementById('chunkCount');

let selectedFile = null;

// ============================================
// FILE UPLOAD
// ============================================

fileInput.addEventListener('change', (e) => {
    handleFileSelect(e.target.files[0]);
});

dropZone.addEventListener('dragover', (e) => {
    e.preventDefault();
    dropZone.classList.add('drag-over');
});

dropZone.addEventListener('dragleave', () => {
    dropZone.classList.remove('drag-over');
});

dropZone.addEventListener('drop', (e) => {
    e.preventDefault();
    dropZone.classList.remove('drag-over');
    handleFileSelect(e.dataTransfer.files[0]);
});

function handleFileSelect(file) {
    if (!file) return;
    
    const validTypes = ['application/pdf', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'text/plain'];
    if (!validTypes.includes(file.type)) {
        showStatus('Please select a PDF, DOCX, or TXT file', 'error');
        return;
    }
    
    if (file.size > 10 * 1024 * 1024) {
        showStatus('File size must be less than 10MB', 'error');
        return;
    }
    
    selectedFile = file;
    fileName.textContent = file.name;
    fileSize.textContent = `${(file.size / 1024).toFixed(2)} KB`;
    fileInfo.classList.remove('hidden');
    uploadBtn.disabled = false;
    uploadStatus.classList.add('hidden');
}

uploadBtn.addEventListener('click', async () => {
    if (!selectedFile) return;
    
    uploadBtn.disabled = true;
    uploadBtn.classList.add('loading');
    uploadBtn.textContent = 'Uploading...';
    
    const formData = new FormData();
    formData.append('file', selectedFile);
    
    try {
        const response = await fetch(`${API_BASE_URL}/ingest`, {
            method: 'POST',
            body: formData
        });
        
        const result = await response.json();
        
        if (result.status === 'success') {
            showStatus(`✓ Uploaded! ${result.chunks} chunks created.`, 'success');
            selectedFile = null;
            fileInput.value = '';
            fileInfo.classList.add('hidden');
            updateStats();
        } else {
            showStatus(`✗ Upload failed: ${result.message}`, 'error');
        }
        
    } catch (error) {
        showStatus(`✗ Upload failed: ${error.message}`, 'error');
    } finally {
        uploadBtn.classList.remove('loading');
        uploadBtn.textContent = 'Upload Document';
        uploadBtn.disabled = false;
    }
});

clearDataBtn.addEventListener('click', async () => {
    if (!confirm('Delete all documents? This cannot be undone.')) {
        return;
    }
    
    clearDataBtn.disabled = true;
    clearDataBtn.textContent = 'Clearing...';
    
    try {
        const response = await fetch(`${API_BASE_URL}/clear-data`, {
            method: 'DELETE'
        });
        
        const result = await response.json();
        
        if (result.status === 'success') {
            showStatus('✓ All data cleared!', 'success');
            answerSection.classList.add('hidden');
            updateStats();
        } else {
            showStatus(`✗ Clear failed: ${result.message}`, 'error');
        }
        
    } catch (error) {
        showStatus(`✗ Clear failed: ${error.message}`, 'error');
    } finally {
        clearDataBtn.disabled = false;
        clearDataBtn.textContent = '🗑️ Clear All Data';
    }
});

// ============================================
// QUERY
// ============================================

queryBtn.addEventListener('click', async () => {
    const query = queryInput.value.trim();
    const vectorBackend = vectorBackendSelect ? vectorBackendSelect.value : 'opensearch';
    const llmBackend = llmBackendSelect ? llmBackendSelect.value : 'local';
    
    if (!query) {
        alert('Please enter a question');
        return;
    }
    
    queryBtn.disabled = true;
    loadingSpinner.classList.remove('hidden');
    answerSection.classList.add('hidden');
    
    try {
        const response = await fetch(`${API_BASE_URL}/query`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json'
            },
            body: JSON.stringify({ 
                question: query,
                vector_backend: vectorBackend,
                llm_backend: llmBackend
            })
        });
        
        const result = await response.json();
        displayAnswer(result);
        
    } catch (error) {
        answerText.textContent = `Error: ${error.message}`;
        answerSection.classList.remove('hidden');
    } finally {
        queryBtn.disabled = false;
        loadingSpinner.classList.add('hidden');
    }
});

function displayAnswer(result) {
    answerText.textContent = result.answer || 'No answer generated';
    
    chunksContainer.innerHTML = '';
    
    if (result.chunks && result.chunks.length > 0) {
        result.chunks.forEach((chunk, index) => {
            const chunkCard = document.createElement('div');
            chunkCard.className = 'chunk-card fade-in';
            chunkCard.style.animationDelay = `${index * 0.1}s`;
            
            const relevance = chunk.distance !== undefined ? (1 - chunk.distance).toFixed(2) : 'N/A';
            
            chunkCard.innerHTML = `
                <div class="flex justify-between items-start mb-2">
                    <span class="text-xs font-semibold text-indigo-600">${chunk.source}</span>
                    <span class="text-xs text-gray-500">Relevance: ${relevance}</span>
                </div>
                <p class="text-sm text-gray-700 line-clamp-3">${chunk.text}</p>
            `;
            
            chunksContainer.appendChild(chunkCard);
        });
    } else {
        chunksContainer.innerHTML = '<p class="text-gray-500 text-sm italic">No source chunks found</p>';
    }
    
    answerSection.classList.remove('hidden');
    answerSection.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
}

// ============================================
// UTILITY
// ============================================

function showStatus(message, type = 'info') {
    uploadStatus.textContent = message;
    uploadStatus.className = `rounded-lg p-4 text-sm status-${type}`;
    uploadStatus.classList.remove('hidden');
    
    if (type === 'success') {
        setTimeout(() => {
            uploadStatus.classList.add('hidden');
        }, 5000);
    }
}

async function updateStats() {
    try {
        const response = await fetch(`${API_BASE_URL}/stats`);
        const result = await response.json();
        
        chunkCount.textContent = result.total_chunks || 0;
        docCount.textContent = result.estimated_documents || 0;
        
    } catch (error) {
        console.error('Failed to update stats:', error);
    }
}

// ============================================
// INITIALIZATION
// ============================================

document.addEventListener('DOMContentLoaded', () => {
    updateStats();
    
    fetch(`${API_BASE_URL}/`)
        .then(response => response.json())
        .then(data => {
            console.log('✓ Backend connected:', data);
        })
        .catch(error => {
            console.error('✗ Backend connection failed:', error);
            showStatus('⚠️ Cannot connect to backend', 'error');
        });
});

queryInput.addEventListener('keypress', (e) => {
    if (e.key === 'Enter' && !e.shiftKey) {
        e.preventDefault();
        queryBtn.click();
    }
});
