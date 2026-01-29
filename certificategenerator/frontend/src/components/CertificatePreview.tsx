import React from 'react';
import { CertificateData, AWARD_LABELS } from '../types';

interface CertificatePreviewProps {
  data: CertificateData;
  previewUrl: string | null;
}

const CertificatePreview: React.FC<CertificatePreviewProps> = ({ data, previewUrl }) => {
  const getPositionText = () => {
    switch (data.award_type) {
      case '1st': return '1st Place';
      case '2nd': return '2nd Place';
      case '3rd': return '3rd Place';
      case 'bcs_prize': return 'the BCS Prize';
      default: return 'participation';
    }
  };

  const filteredMembers = data.members.filter(m => m.trim());

  return (
    <div>
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Preview</h2>
      <div className="bg-gray-200 p-4 rounded-lg">
        {previewUrl ? (
          <img
            src={previewUrl}
            alt="Certificate Preview"
            className="w-full rounded shadow-lg"
          />
        ) : (
          // Fallback HTML preview
          <div className="aspect-[1.414/1] w-full bg-white shadow-lg rounded overflow-hidden">
            <div className="w-full h-full p-6 flex flex-col items-center justify-between text-center border-4 border-gray-800 font-serif">
              {/* Header */}
              <div className="w-full flex justify-between items-start text-xs">
                <div className="text-left">
                  <p className="font-bold text-hwu-burgundy">Heriot-Watt</p>
                  <p className="text-gray-600">University</p>
                </div>
                <div className="text-right">
                  <p className="font-bold text-bcs-blue">BCS</p>
                  <p className="text-gray-600">The Chartered Institute for IT</p>
                </div>
              </div>

              {/* Main Content */}
              <div className="flex flex-col items-center text-center flex-1 justify-center">
                <p className="text-sm uppercase tracking-widest text-gray-600">
                  Certificate of {data.award_type === 'participation' ? 'Participation' : 'Achievement'}
                </p>
                <p className="mt-4 text-xs text-gray-700">This is to certify that</p>
                <p className="mt-2 text-xl font-bold text-gray-800">{data.team_name || 'Team Name'}</p>
                <p className="mt-2 text-sm text-gray-700">
                  {filteredMembers.length > 0 ? filteredMembers.join(', ') : 'Team Members'}
                </p>
                <p className="mt-4 text-xs text-gray-700">
                  achieved {getPositionText()} in the
                </p>
                <p className="mt-1 text-sm font-semibold text-gray-800">
                  Heriot-Watt Programming Competition 2026
                </p>
                <p className="text-xs text-gray-600">31/01/2026</p>
              </div>

              {/* Footer */}
              <div className="w-1/3 text-left">
                <div className="border-t-2 border-gray-800 pt-1">
                  <p className="text-xs text-gray-700">On behalf of Heriot-Watt University</p>
                </div>
              </div>
            </div>
          </div>
        )}
      </div>
      <p className="text-sm text-gray-500 mt-2 text-center">
        {previewUrl ? 'Server-rendered preview' : 'Click "Preview Certificate" to see the final design'}
      </p>
    </div>
  );
};

export default CertificatePreview;
