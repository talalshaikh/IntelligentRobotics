export type AwardType = '1st' | '2nd' | '3rd' | 'bcs_prize' | 'participation';

export interface CertificateData {
  team_name: string;
  members: string[];
  award_type: AwardType;
}

export const AWARD_LABELS: Record<AwardType, string> = {
  '1st': '1st Place',
  '2nd': '2nd Place',
  '3rd': '3rd Place',
  'bcs_prize': 'BCS Prize',
  'participation': 'Participation'
};
