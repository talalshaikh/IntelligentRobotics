import { useState } from 'react';
import CertificateForm from './components/CertificateForm';
import CertificatePreview from './components/CertificatePreview';
import { CertificateData } from './types';

function App() {
  const [certificateData, setCertificateData] = useState<CertificateData>({
    team_name: 'Team Alpha',
    members: ['Alice Smith', 'Bob Jones', 'Charlie Brown'],
    award_type: '1st',
  });
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const handlePreview = async () => {
    setLoading(true);
    try {
      const response = await fetch('/api/certificate/preview', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(certificateData),
      });
      const blob = await response.blob();
      const url = URL.createObjectURL(blob);
      setPreviewUrl(url);
    } catch (error) {
      console.error('Preview failed:', error);
    }
    setLoading(false);
  };

  const handleDownload = async () => {
    setLoading(true);
    try {
      const response = await fetch('/api/certificate/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(certificateData),
      });
      const blob = await response.blob();
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `${certificateData.team_name.replace(/\s+/g, '_')}_certificate.pdf`;
      a.click();
      URL.revokeObjectURL(url);
    } catch (error) {
      console.error('Download failed:', error);
    }
    setLoading(false);
  };

  return (
    <div className="min-h-screen bg-gray-100 p-4 sm:p-6 md:p-8">
      <header className="max-w-7xl mx-auto mb-8">
        <h1 className="text-3xl font-bold text-hwu-burgundy">
          HWU Programming Competition 2026
        </h1>
        <p className="text-gray-600">Certificate Generator</p>
      </header>
      <main className="max-w-7xl mx-auto grid grid-cols-1 lg:grid-cols-2 gap-8">
        <CertificateForm
          data={certificateData}
          setData={setCertificateData}
          onPreview={handlePreview}
          onDownload={handleDownload}
          loading={loading}
        />
        <CertificatePreview data={certificateData} previewUrl={previewUrl} />
      </main>
    </div>
  );
}

export default App;
