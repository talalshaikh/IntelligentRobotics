import React from 'react';
import { CertificateData } from '../types';

interface CertificatePreviewProps {
  data: CertificateData;
}

const AWARD_DESCRIPTIONS: Record<string, string> = {
  '1st': 'for securing First Place',
  '2nd': 'for securing Second Place',
  '3rd': 'for securing Third Place',
  'bcs_prize': 'for earning the BCS Special Prize',
  'participation': 'for outstanding participation',
};

const CertificatePreview: React.FC<CertificatePreviewProps> = ({ data }) => {
  const filteredMembers = data.members.filter(m => m.trim());
  const isParticipation = data.award_type === 'participation';

  return (
    <div>
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Live Preview</h2>
      <div className="bg-gray-200 p-4 rounded-lg">
        {/* A4 Landscape aspect ratio: 297/210 = 1.414 */}
        <div className="aspect-[1.414/1] w-full bg-white shadow-xl rounded overflow-hidden">
          {/* Certificate Content */}
          <div className="w-full h-full relative p-[3%]">
            {/* Outer Border */}
            <div className="absolute inset-[2%] border-[3px] border-[#980031] pointer-events-none"></div>
            {/* Inner Border */}
            <div className="absolute inset-[4%] border-[2px] border-[#0067B3] pointer-events-none"></div>

            {/* Content */}
            <div className="relative h-full flex flex-col items-center justify-between py-[5%] px-[8%] font-serif">
              {/* Header with logos */}
              <div className="w-full flex justify-between items-start">
                {/* HWU Logo */}
                <div className="border border-[#980031] px-3 py-2 text-center">
                  <p className="font-bold text-[#980031] text-[0.6rem] sm:text-xs">Heriot-Watt</p>
                  <p className="text-gray-600 text-[0.5rem] sm:text-[0.6rem]">University</p>
                </div>
                {/* BCS Logo */}
                <div className="border border-[#0067B3] px-3 py-2 text-center">
                  <p className="font-bold text-[#0067B3] text-[0.6rem] sm:text-xs">BCS</p>
                  <p className="text-gray-600 text-[0.4rem] sm:text-[0.5rem]">The Chartered</p>
                  <p className="text-gray-600 text-[0.4rem] sm:text-[0.5rem]">Institute for IT</p>
                </div>
              </div>

              {/* Main Content */}
              <div className="flex flex-col items-center text-center flex-1 justify-center -mt-4">
                {/* Title */}
                <p className="text-[0.7rem] sm:text-base md:text-xl font-bold text-[#980031] tracking-wide">
                  CERTIFICATE OF {isParticipation ? 'PARTICIPATION' : 'ACHIEVEMENT'}
                </p>

                {/* Certify text */}
                <p className="mt-3 sm:mt-4 text-[0.5rem] sm:text-xs text-gray-600 italic">
                  This is to certify that
                </p>

                {/* Team Name */}
                <p className="mt-2 sm:mt-3 text-[0.8rem] sm:text-lg md:text-2xl font-bold text-gray-800">
                  {data.team_name || 'Team Name'}
                </p>

                {/* Members */}
                <p className="mt-1 sm:mt-2 text-[0.5rem] sm:text-xs md:text-sm text-gray-700">
                  {filteredMembers.length > 0 ? filteredMembers.join(', ') : 'Team Members'}
                </p>

                {/* Achievement */}
                <p className="mt-3 sm:mt-4 text-[0.45rem] sm:text-xs text-gray-600 italic">
                  {AWARD_DESCRIPTIONS[data.award_type]}
                </p>

                {/* In the */}
                <p className="mt-2 text-[0.4rem] sm:text-[0.6rem] text-gray-600">
                  in the
                </p>

                {/* Competition Name */}
                <p className="mt-1 text-[0.55rem] sm:text-sm md:text-base font-semibold text-[#980031]">
                  Heriot-Watt Programming Competition 2026
                </p>

                {/* Date */}
                <p className="mt-1 text-[0.4rem] sm:text-xs text-gray-600">
                  31 January 2026
                </p>
              </div>

              {/* Footer - Signature */}
              <div className="w-2/5 text-center">
                <div className="border-t-2 border-[#980031] pt-1">
                  <p className="text-[0.4rem] sm:text-[0.6rem] text-gray-700">
                    On behalf of Heriot-Watt University
                  </p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      <p className="text-sm text-gray-500 mt-3 text-center">
        Preview updates as you type. Click "Download PDF" to get the final certificate.
      </p>
    </div>
  );
};

export default CertificatePreview;
