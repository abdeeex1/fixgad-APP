import { useEffect, useState } from 'react';
import { ScrollView, StyleSheet, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { Button } from '../../src/components/ui/Button';
import { Input } from '../../src/components/ui/Input';
import { colors, spacing } from '../../src/theme/tokens';
import { supabase } from '../../src/services/supabase';

type EligibleRequest = {
  id: string;
  title: string;
  description: string;
  status: string;
  preferredRadiusMeters: number;
  createdAt: string;
};

export default function Nearby() {
  const { t } = useTranslation();
  const [requests, setRequests] = useState<EligibleRequest[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [price, setPrice] = useState<Record<string, string>>({});
  const [message, setMessage] = useState<Record<string, string>>({});
  const [estimatedArrival, setEstimatedArrival] = useState<Record<string, string>>({});
  const [submitting, setSubmitting] = useState<string | null>(null);

  const load = async () => {
    setLoading(true);
    setError(null);
    if (!supabase) {
      setError(t('backendUnavailable'));
      setLoading(false);
      return;
    }
    const { data, error: queryError } = await supabase
      .from('service_requests')
      .select(
        'id, title, description, status, preferred_radius_meters, created_at',
      )
      .in('status', ['open', 'offered'])
      .order('created_at', { ascending: false });
    if (queryError) setError(queryError.message);
    else {
      setRequests(
        (data ?? []).map((item) => ({
          id: item.id,
          title: item.title,
          description: item.description,
          status: item.status,
          preferredRadiusMeters: item.preferred_radius_meters,
          createdAt: item.created_at,
        })),
      );
    }
    setLoading(false);
  };

  useEffect(() => {
    void Promise.resolve().then(load);
  }, []);

  const submitOffer = async (requestId: string) => {
    if (!supabase) return;
    const numericPrice = Number(price[requestId]);
    if (!Number.isFinite(numericPrice) || numericPrice < 0) {
      setError(t('invalidPrice'));
      return;
    }
    let estimatedArrivalAt: string | null = null;
    const arrivalText = estimatedArrival[requestId]?.trim();
    if (arrivalText) {
      const parsed = new Date(arrivalText);
      if (Number.isNaN(parsed.getTime())) {
        setError(t('invalidArrival'));
        return;
      }
      estimatedArrivalAt = parsed.toISOString();
    }
    setSubmitting(requestId);
    setError(null);
    const { error: rpcError } = await supabase.rpc('submit_offer', {
      p_request_id: requestId,
      p_proposed_price: numericPrice,
      p_message: message[requestId]?.trim() || null,
      p_valid_until: null,
      p_estimated_arrival_at: estimatedArrivalAt,
    });
    setSubmitting(null);
    if (rpcError) setError(rpcError.message);
    else await load();
  };

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
      <AppText style={styles.title}>{t('nearby')}</AppText>
      {loading ? (
        <Card><AppText style={styles.detail}>{t('loadingEligibleRequests')}</AppText></Card>
      ) : error ? (
        <Card>
          <Badge label={t('error')} tone="danger" />
          <AppText style={styles.detail}>{error}</AppText>
          <Button label={t('retry')} variant="secondary" onPress={load} style={{ marginTop: spacing.md }} />
        </Card>
      ) : requests.length === 0 ? (
        <Card>
          <Badge label={t('waitingForMissions')} tone="warning" />
          <AppText style={styles.emptyTitle}>{t('noEligibleRequests')}</AppText>
          <AppText style={styles.detail}>
            {t('eligibleRequestDetail')}
          </AppText>
        </Card>
      ) : (
        requests.map((item) => (
          <Card key={item.id} style={styles.card}>
            <Badge label={`${item.preferredRadiusMeters / 1000} ${t('kmRadius')}`} tone="neutral" />
            <AppText style={styles.emptyTitle}>{item.title}</AppText>
            <AppText style={styles.detail}>{item.description}</AppText>
            <View style={styles.form}>
              <Input
                value={price[item.id] ?? ''}
                onChangeText={(value) => setPrice((current) => ({ ...current, [item.id]: value }))}
                placeholder={t('proposedPrice')}
                keyboardType="decimal-pad"
              />
              <Input
                value={message[item.id] ?? ''}
                onChangeText={(value) => setMessage((current) => ({ ...current, [item.id]: value }))}
                placeholder={t('offerMessage')}
                multiline
              />
              <Input
                value={estimatedArrival[item.id] ?? ''}
                onChangeText={(value) =>
                  setEstimatedArrival((current) => ({
                    ...current,
                    [item.id]: value,
                  }))
                }
                placeholder={t('arrivalDateInput')}
              />
              <Button
                label={submitting === item.id ? t('submittingOffer') : t('submitOffer')}
                onPress={() => submitOffer(item.id)}
                disabled={submitting === item.id}
              />
            </View>
          </Card>
        ))
      )}
      </ScrollView>
    </Screen>
  );
}
const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  title: {
    fontSize: 28,
    fontWeight: '800',
    color: colors.forest,
    marginBottom: 16,
  },
  card: { marginBottom: spacing.md },
  form: { gap: spacing.sm, marginTop: spacing.md },
  emptyTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
