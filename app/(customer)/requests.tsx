import { useEffect, useState } from 'react';
import { ScrollView, StyleSheet } from 'react-native';
import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Button } from '../../src/components/ui/Button';
import { Badge } from '../../src/components/ui/Badge';
import { colors, spacing } from '../../src/theme/tokens';
import {
  marketplace,
  ServiceRequestSummary,
} from '../../src/services/marketplace';
import { supabase } from '../../src/services/supabase';

type RequestOffer = {
  id: string;
  requestId: string;
  status: string;
  proposedPrice: number;
  message: string | null;
  hrayfiProfileId: string;
  ratingAverage: number | null;
  ratingCount: number | null;
  estimatedArrival: string | null;
};

const statusKey: Record<string, string> = {
  draft: 'statusDraft',
  open: 'statusOpen',
  offered: 'statusOffered',
  matched: 'statusMatched',
  completed: 'statusCompleted',
  cancelled: 'statusCancelled',
  expired: 'statusExpired',
  submitted: 'statusSubmitted',
  accepted: 'statusAccepted',
  rejected: 'statusRejected',
  withdrawn: 'statusWithdrawn',
};

export default function Requests() {
  const { t } = useTranslation();
  const router = useRouter();
  const [detail, setDetail] = useState<string | null>(null);
  const [items, setItems] = useState<ServiceRequestSummary[]>([]);
  const [offers, setOffers] = useState<RequestOffer[]>([]);
  const [actionError, setActionError] = useState<string | null>(null);
  const [accepting, setAccepting] = useState<string | null>(null);
  useEffect(() => {
    marketplace.requests.list().then((response) => {
      setDetail(
        response.status.state === 'ready'
          ? t('requestsLoaded')
          : response.status.detail ?? t('requestLoadUnavailable'),
      );
      setItems(response.items);
      if (response.items.length > 0 && supabase) {
        supabase
          .from('offers')
          .select(
            'id, request_id, status, proposed_price, message, estimated_arrival_at, hrayfi_profile_id, hrayfi_profiles(rating_average, rating_count)',
          )
          .in(
            'request_id',
            response.items.map((item) => item.id),
          )
          .order('created_at', { ascending: false })
          .then(({ data, error }) => {
            if (error) setActionError(error.message);
            else {
              setOffers(
                (data ?? []).map((offer) => {
                  const profile = offer.hrayfi_profiles?.[0];
                  return {
                    id: offer.id,
                    requestId: offer.request_id,
                    status: offer.status,
                    proposedPrice: Number(offer.proposed_price),
                    message: offer.message,
                    hrayfiProfileId: offer.hrayfi_profile_id,
                    ratingAverage:
                      profile?.rating_average == null
                        ? null
                        : Number(profile.rating_average),
                    ratingCount:
                      profile?.rating_count == null
                        ? null
                        : Number(profile.rating_count),
                    estimatedArrival: offer.estimated_arrival_at,
                  };
                }),
              );
            }
          });
      }
    });
  }, [t]);

  const acceptOffer = async (offerId: string) => {
    if (!supabase) return;
    setAccepting(offerId);
    setActionError(null);
    const { data: bookingId, error } = await supabase.rpc(
      'accept_service_offer',
      { p_offer_id: offerId },
    );
    setAccepting(null);
    if (error) setActionError(error.message);
    else if (bookingId) {
      setDetail(t('offerAccepted'));
      setOffers((current) =>
        current.map((offer) =>
          offer.id === offerId
            ? { ...offer, status: 'accepted' }
            : offer.requestId ===
                offers.find((item) => item.id === offerId)?.requestId
              ? { ...offer, status: 'rejected' }
              : offer,
        ),
      );
      setItems((current) =>
        current.map((item) =>
          item.id ===
          offers.find((offer) => offer.id === offerId)?.requestId
            ? { ...item, status: 'matched' }
            : item,
        ),
      );
    }
  };
  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
        <AppText style={styles.title}>{t('requests')}</AppText>
        {items.length === 0 ? (
          <Card>
            <Badge label={t('requestData')} tone="warning" />
            <AppText style={styles.emptyTitle}>{t('noRequestHistory')}</AppText>
            <AppText style={styles.detail}>
              {detail ?? t('loadingRequestData')}
            </AppText>
          </Card>
        ) : (
          items.map((item) => (
            <Card key={item.id} style={styles.requestCard}>
              <Badge
                label={t(statusKey[item.status] ?? item.status)}
                tone="neutral"
              />
              <AppText style={styles.emptyTitle}>{item.title}</AppText>
              <AppText style={styles.detail}>{item.description}</AppText>
              {offers
                .filter((offer) => offer.requestId === item.id)
                .map((offer) => (
                  <Card key={offer.id} style={styles.offerCard}>
                    <Badge
                      label={t(statusKey[offer.status] ?? offer.status)}
                      tone={offer.status === 'accepted' ? 'success' : 'neutral'}
                    />
                    <AppText style={styles.emptyTitle}>
                      {offer.proposedPrice.toFixed(2)} MAD
                    </AppText>
                    {offer.ratingAverage !== null ? (
                      <AppText style={styles.detail}>
                        {t('rating')} {offer.ratingAverage.toFixed(1)} · {offer.ratingCount ?? 0} {t('reviews')}
                      </AppText>
                    ) : (
                      <AppText style={styles.detail}>{t('ratingUnavailable')}</AppText>
                    )}
                    {offer.message ? (
                      <AppText style={styles.detail}>{offer.message}</AppText>
                    ) : null}
                    {offer.estimatedArrival ? (
                      <AppText style={styles.detail}>
                        {t('estimatedArrival')}:{' '}
                        {new Date(offer.estimatedArrival).toLocaleString()}
                      </AppText>
                    ) : null}
                    {offer.status === 'submitted' &&
                    item.status !== 'matched' &&
                    item.status !== 'cancelled' ? (
                      <Button
                        label={
                          accepting === offer.id
                            ? t('acceptingOffer')
                            : t('acceptOffer')
                        }
                        onPress={() => acceptOffer(offer.id)}
                        disabled={accepting !== null}
                        style={{ marginTop: spacing.md }}
                      />
                    ) : null}
                  </Card>
                ))}
            </Card>
          ))
        )}
        {actionError ? (
          <AppText style={styles.detail}>{actionError}</AppText>
        ) : null}
        <Button
          label={t('createRequest')}
          onPress={() => router.push('/(customer)/request')}
          style={{ marginTop: spacing.md }}
        />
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
  emptyTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
  requestCard: { marginBottom: spacing.sm },
  offerCard: { marginTop: spacing.md, padding: spacing.md },
});
