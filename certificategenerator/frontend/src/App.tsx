import { useState } from 'react';
import CertificateForm from './components/CertificateForm';
import CertificatePreview from './components/CertificatePreview';
import { CertificateData } from './types';
import { generateCertificatePDF, downloadPDF } from './lib/pdfGenerator';

function App() {
  const [certificateData, setCertificateData] = useState<CertificateData>({
    team_name: 'Team Alpha',
    members: ['Alice Smith', 'Bob Jones', 'Charlie Brown'],
    award_type: '1st',
  });
  const [loading, setLoading] = useState(false);

  const handleDownload = async () => {
    if (!certificateData.team_name.trim() || !certificateData.members[0]?.trim()) {
      alert('Please enter a team name and at least one member');
      return;
    }

    setLoading(true);
    try {
      const pdfBytes = await generateCertificatePDF({
        teamName: certificateData.team_name,
        members: certificateData.members.filter(m => m.trim()),
        awardType: certificateData.award_type,
      });
      const filename = `${certificateData.team_name.replace(/\s+/g, '_')}_certificate.pdf`;
      downloadPDF(pdfBytes, filename);
    } catch (error) {
      console.error('PDF generation failed:', error);
      alert('Failed to generate certificate. Please try again.');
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
          onDownload={handleDownload}
          loading={loading}
        />
        <CertificatePreview data={certificateData} />
      </main>
      <footer className="max-w-7xl mx-auto mt-8 text-center text-gray-500 text-sm">
        <p>Heriot-Watt University & BCS - The Chartered Institute for IT</p>
      </footer>
    </div>
  );
}

export default App;
