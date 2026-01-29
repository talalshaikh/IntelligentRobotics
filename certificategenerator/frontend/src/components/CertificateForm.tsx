import React from 'react';
import { CertificateData, AwardType, AWARD_LABELS } from '../types';
import SelectInput from './SelectInput';
import TextInput from './TextInput';

interface CertificateFormProps {
  data: CertificateData;
  setData: React.Dispatch<React.SetStateAction<CertificateData>>;
  onPreview: () => void;
  onDownload: () => void;
  loading: boolean;
}

const AWARD_OPTIONS = Object.entries(AWARD_LABELS).map(([value, label]) => ({
  value,
  label,
}));

const CertificateForm: React.FC<CertificateFormProps> = ({
  data,
  setData,
  onPreview,
  onDownload,
  loading
}) => {
  const handleMemberChange = (index: number, value: string) => {
    const newMembers = [...data.members];
    newMembers[index] = value;
    // Keep array size at 3, filter empty only on submit
    setData({ ...data, members: newMembers });
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    onPreview();
  };

  return (
    <div className="bg-white p-6 sm:p-8 rounded-lg shadow-lg">
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Certificate Details</h2>
      <form className="space-y-6" onSubmit={handleSubmit}>
        <TextInput
          label="Team Name"
          name="teamName"
          value={data.team_name}
          onChange={(e) => setData({ ...data, team_name: e.target.value })}
          placeholder="e.g., The Code Crusaders"
          required
        />

        <SelectInput
          label="Award Type"
          name="awardType"
          value={data.award_type}
          onChange={(e) => setData({ ...data, award_type: e.target.value as AwardType })}
          options={AWARD_OPTIONS}
        />

        <div>
          <h3 className="text-lg font-medium text-gray-800 mb-3">Team Members</h3>
          <div className="space-y-4">
            <TextInput
              label="Member 1"
              name="member0"
              value={data.members[0] || ''}
              onChange={(e) => handleMemberChange(0, e.target.value)}
              placeholder="Required"
              required
            />
            <TextInput
              label="Member 2"
              name="member1"
              value={data.members[1] || ''}
              onChange={(e) => handleMemberChange(1, e.target.value)}
              placeholder="Optional"
            />
            <TextInput
              label="Member 3"
              name="member2"
              value={data.members[2] || ''}
              onChange={(e) => handleMemberChange(2, e.target.value)}
              placeholder="Optional"
            />
          </div>
        </div>

        <div className="pt-4 space-y-3">
          <button
            type="submit"
            disabled={loading}
            className="w-full flex justify-center py-3 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-hwu-burgundy hover:bg-opacity-90 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-hwu-burgundy disabled:opacity-50"
          >
            {loading ? 'Loading...' : 'Preview Certificate'}
          </button>
          <button
            type="button"
            onClick={onDownload}
            disabled={loading}
            className="w-full flex justify-center py-3 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-bcs-blue hover:bg-opacity-90 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-bcs-blue disabled:opacity-50"
          >
            {loading ? 'Loading...' : 'Download PDF'}
          </button>
        </div>
      </form>
    </div>
  );
};

export default CertificateForm;
