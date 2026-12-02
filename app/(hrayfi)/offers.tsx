import { useCallback, useEffect, useState } from 'react';
import { ScrollView, StyleSheet } from 'react-native';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';
import { supabase } from '../../src/services/supabase';
import { useTranslation } from 'react-i18next';

type SubmittedOffer = {
  id: string;
  status: string;
  proposedPrice: number;
  message: string | null;
  estimatedArrival: string | null;
};

const statusKey: Record<string, string> = {
  submitted: 'statusSubmitted',
  accepted: 'statusAccepted',
  rejected: 'statusRejected',
  withdrawn: 'statusWithdrawn',
  expired: 'statusExpired',
};

export default function Offers() {
  const { t } = useTranslation();
  const [offers, setOffers] = useState<SubmittedOffer[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    if (!supabase) {
      setError(t('backendUnavailable'));
      setLoading(false);
      return;
    }
    const { data, error: queryError } = await supabase
      .from('offers')
      .select('id, status, proposed_price, message, estimated_arrival_at')
      .order('created_at', { ascending: false });
    if (queryError) setError(queryError.message);
    else {
      setOffers(
        (data ?? []).map((offer) => ({
          id: offer.id,
          status: offer.status,
          proposedPrice: Number(offer.proposed_price),
          message: offer.message,
          estimatedArrival: offer.estimated_arrival_at,
        })),
      );
    }
    setLoading(false);
  }, [t]);

  useEffect(() => {
    void load();
  }, [load]);

  const withdraw = async (offerId: string) => {
    if (!supabase) return;
    const { error: rpcError } = await supabase.rpc('withdraw_offer', {
      p_offer_id: offerId,
    });
    if (rpcError) setError(rpcError.message);
    else await load();
  };

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
        <AppText style={styles.title}>{t('myOffers')}</AppText>
        {loading ? (
          <Card><AppText style={styles.detail}>{t('loadingOffers')}</AppText></Card>
        ) : error ? (
          <Card>
            <Badge label={t('error')} tone="danger" />
            <AppText style={styles.detail}>{error}</AppText>
            <Button label={t('retry')} variant="secondary" onPress={load} style={{ marginTop: spacing.md }} />
          </Card>
        ) : offers.length === 0 ? (
          <Card>
            <Badge label={t('noOffers')} tone="neutral" />
            <AppText style={styles.emptyTitle}>{t('noOfferHistory')}</AppText>
          </Card>
        ) : (
          offers.map((offer) => (
            <Card key={offer.id} style={styles.offerCard}>
              <Badge label={t(statusKey[offer.status] ?? offer.status)} tone={offer.status === 'accepted' ? 'success' : 'neutral'} />
              <AppText style={styles.emptyTitle}>{offer.proposedPrice.toFixed(2)} MAD</AppText>
              {offer.message ? <AppText style={styles.detail}>{offer.message}</AppText> : null}
              {offer.estimatedArrival ? (
                <AppText style={styles.detail}>
                  {t('estimatedArrival')}: {new Date(offer.estimatedArrival).toLocaleString()}
                </AppText>
              ) : null}
              {offer.status === 'submitted' ? (
                <Button
                  label={t('withdrawOffer')}
                  variant="secondary"
                  onPress={() => withdraw(offer.id)}
                  style={{ marginTop: spacing.md }}
                />
              ) : null}
            </Card>
          ))
        )}
      </ScrollView>
    </Screen>
  );
}

const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  title: { color: colors.forest, fontSize: 28, fontWeight: '800', marginBottom: spacing.lg },
  emptyTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
  offerCard: { marginBottom: spacing.md },
});
