import React from 'react';
import { CertificateData } from '../types';

interface CertificatePreviewProps {
  data: CertificateData;
}

const AWARD_STYLES: Record<string, { color: string; medalColor: string }> = {
  '1st': { color: '#C9A227', medalColor: '#D4AF37' },
  '2nd': { color: '#71706E', medalColor: '#A8A9AD' },
  '3rd': { color: '#A0522D', medalColor: '#CD7F32' },
  'bcs_prize': { color: '#006747', medalColor: '#228B22' },
  'participation': { color: '#006747', medalColor: '#228B22' },
};

const AWARD_TEXT: Record<string, { main: string; super?: string }> = {
  '1st': { main: 'PLACE', super: '1ST' },
  '2nd': { main: 'PLACE', super: '2ND' },
  '3rd': { main: 'PLACE', super: '3RD' },
  'bcs_prize': { main: 'BCS SPECIAL PRIZE' },
  'participation': { main: 'PARTICIPATION' },
};

// Circuit board SVG pattern
const CircuitPattern = () => (
  <svg className="absolute right-0 top-0 h-full w-2/5 opacity-15" viewBox="0 0 200 300" preserveAspectRatio="xMaxYMid slice">
    <defs>
      <pattern id="circuit" x="0" y="0" width="40" height="40" patternUnits="userSpaceOnUse">
        <path d="M20 0 L20 15 M20 25 L20 40 M0 20 L15 20 M25 20 L40 20" stroke="#006747" strokeWidth="1" fill="none"/>
        <circle cx="20" cy="20" r="2" fill="#006747"/>
      </pattern>
    </defs>
    <rect width="200" height="300" fill="url(#circuit)"/>
    <path d="M30 20 L30 80 L80 80 L80 120 L120 120" stroke="#006747" strokeWidth="1.5" fill="none"/>
    <path d="M150 40 L150 100 L100 100" stroke="#006747" strokeWidth="1.5" fill="none"/>
    <path d="M20 180 L70 180 L70 220 L110 220" stroke="#006747" strokeWidth="1.5" fill="none"/>
    <path d="M160 150 L160 200 L120 200 L120 250" stroke="#006747" strokeWidth="1.5" fill="none"/>
    <circle cx="30" cy="80" r="3" fill="#006747"/>
    <circle cx="80" cy="120" r="3" fill="#006747"/>
    <circle cx="150" cy="40" r="3" fill="#006747"/>
    <circle cx="100" cy="100" r="3" fill="#006747"/>
    <circle cx="110" cy="220" r="3" fill="#006747"/>
    <circle cx="120" cy="250" r="3" fill="#006747"/>
  </svg>
);

// Medal component
const Medal = ({ type }: { type: string }) => {
  const style = AWARD_STYLES[type] || AWARD_STYLES['participation'];

  if (type === 'bcs_prize') {
    // Green ribbon for BCS
    return (
      <svg className="w-6 h-8 sm:w-10 sm:h-12 md:w-12 md:h-16" viewBox="0 0 48 64">
        <ellipse cx="24" cy="18" rx="14" ry="16" fill={style.medalColor}/>
        <path d="M14 28 L14 58 L24 50 L34 58 L34 28 Q24 36 14 28" fill={style.medalColor}/>
        <ellipse cx="20" cy="14" rx="4" ry="5" fill="white" opacity="0.25"/>
      </svg>
    );
  }

  // Medal for places
  return (
    <svg className="w-6 h-8 sm:w-10 sm:h-12 md:w-12 md:h-16" viewBox="0 0 48 64">
      {/* Ribbon */}
      <path d="M18 0 L18 22 L24 18 L30 22 L30 0" fill={style.medalColor} opacity="0.9"/>
      {/* Medal */}
      <circle cx="24" cy="42" r="18" fill={style.medalColor}/>
      <circle cx="24" cy="42" r="14" fill="none" stroke="white" strokeWidth="2" opacity="0.4"/>
      <circle cx="24" cy="42" r="9" fill="none" stroke="white" strokeWidth="1" opacity="0.25"/>
      {/* Shine */}
      <ellipse cx="18" cy="36" rx="4" ry="6" fill="white" opacity="0.25"/>
    </svg>
  );
};

const CertificatePreview: React.FC<CertificatePreviewProps> = ({ data }) => {
  const filteredMembers = data.members.filter(m => m.trim());
  const awardStyle = AWARD_STYLES[data.award_type] || AWARD_STYLES['participation'];
  const awardText = AWARD_TEXT[data.award_type] || AWARD_TEXT['participation'];

  return (
    <div>
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Live Preview</h2>
      <div className="bg-gray-300 p-3 rounded-lg">
        {/* A4 Landscape aspect ratio */}
        <div className="aspect-[1.414/1] w-full bg-gradient-to-br from-white to-gray-50 shadow-xl rounded overflow-hidden relative">
          {/* Circuit Pattern Background */}
          <CircuitPattern />

          {/* Border */}
          <div className="absolute inset-[2%] border border-gray-300 pointer-events-none"></div>

          {/* Content */}
          <div className="relative h-full flex flex-col p-[4%]">
            {/* Header - Logos */}
            <div className="flex justify-between items-start">
              {/* HWU Logo */}
              <img
                src="/logos/hwu-logo.png"
                alt="Heriot-Watt University"
                className="h-6 sm:h-8 md:h-12 lg:h-14 w-auto object-contain"
              />

              {/* BCS Logo */}
              <img
                src="/logos/bcs-logo.png"
                alt="BCS"
                className="h-6 sm:h-8 md:h-10 lg:h-12 w-auto object-contain"
              />
            </div>

            {/* Competition Title */}
            <div className="text-center mt-1 sm:mt-2">
              <p className="text-[#006747] text-[0.4rem] sm:text-xs md:text-sm font-medium tracking-wide">
                Heriot-Watt Programming Competition 2026
              </p>
            </div>

            {/* Certificate Title */}
            <div className="text-center mt-1 sm:mt-2">
              <h1 className="text-[#1a1a1a] text-[0.55rem] sm:text-sm md:text-lg lg:text-2xl font-bold tracking-wider">
                CERTIFICATE OF ACHIEVEMENT
              </h1>
            </div>

            {/* Award Type with Medal */}
            <div className="flex items-center justify-center gap-1 sm:gap-2 mt-2 sm:mt-4">
              <div className="flex items-baseline">
                {awardText.super && (
                  <span
                    className="text-[0.7rem] sm:text-xl md:text-3xl lg:text-4xl font-black italic"
                    style={{ color: awardStyle.color }}
                  >
                    {awardText.super}
                  </span>
                )}
                <span
                  className={`font-black italic ml-0.5 sm:ml-1 ${awardText.super ? 'text-[0.5rem] sm:text-lg md:text-2xl lg:text-3xl' : 'text-[0.5rem] sm:text-base md:text-xl lg:text-2xl'}`}
                  style={{ color: awardStyle.color }}
                >
                  {awardText.main}
                </span>
              </div>
              <Medal type={data.award_type} />
            </div>

            {/* Team Info */}
            <div className="flex-1 flex flex-col justify-center space-y-2 sm:space-y-4 mt-2 sm:mt-4 px-[3%]">
              {/* Team Name */}
              <div className="flex items-end gap-2">
                <span className="text-[#1a1a1a] text-[0.35rem] sm:text-xs md:text-sm font-medium whitespace-nowrap">
                  Presented to Team:
                </span>
                <div className="flex-1 border-b border-gray-400 pb-0.5">
                  <span className="text-[#1a1a1a] text-[0.35rem] sm:text-xs md:text-sm font-semibold">
                    {data.team_name || ''}
                  </span>
                </div>
              </div>

              {/* Team Members */}
              <div>
                <span className="text-[#1a1a1a] text-[0.35rem] sm:text-xs md:text-sm font-medium">
                  Team Members:
                </span>
                <div className="mt-0.5 sm:mt-1 space-y-1 sm:space-y-2 ml-2 sm:ml-4">
                  {[0, 1, 2].map((i) => (
                    <div key={i} className="border-b border-gray-400 pb-0.5 max-w-[80%]">
                      <span className="text-[#1a1a1a] text-[0.3rem] sm:text-[0.65rem] md:text-xs">
                        {filteredMembers[i] || ''}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            {/* Footer - Signature */}
            <div className="mt-auto pt-1 sm:pt-2">
              <div className="w-1/2 mx-auto">
                <div className="border-t border-gray-400 pt-0.5 sm:pt-1">
                  <p className="text-center text-[0.25rem] sm:text-[0.5rem] md:text-xs text-gray-500">
                    Signed on behalf of Heriot-Watt University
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
