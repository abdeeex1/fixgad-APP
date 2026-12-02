import { AppText } from './AppText';
import { Card } from './Card';

export function FoundationState({
  title,
  detail,
}: {
  title: string;
  detail: string;
}) {
  return (
    <Card>
      <AppText style={{ fontWeight: '800', fontSize: 18, marginBottom: 8 }}>
        {title}
      </AppText>
      <AppText style={{ color: '#6D716C' }}>{detail}</AppText>
    </Card>
  );
}
