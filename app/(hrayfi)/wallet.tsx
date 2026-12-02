import { useCallback, useEffect, useState } from 'react';
import { ScrollView, StyleSheet, View, Pressable, Image } from 'react-native';
import { useTranslation } from 'react-i18next';
import * as ImagePicker from 'expo-image-picker';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';
import { useAuth } from '../../src/context/AuthContext';
import { supabase } from '../../src/services/supabase';

type WalletTransaction = {
  id: string;
  type: string;
  amount: number;
  balanceAfter: number;
  reference: string | null;
  createdAt: string;
};

type TopupSettings = {
  enabled: boolean;
  conversionRate: number;
  minAmount: number;
  maxAmount: number;
  presetAmounts: number[];
  beneficiaryName: string | null;
  bankName: string | null;
  branch: string | null;
  rib: string | null;
  iban: string | null;
  swift: string | null;
  instructions: string | null;
};

type TopupRequest = {
  id: string;
  amount: number;
  reference: string;
  status: string;
};

function getTransactionLabel(type: string, t: (key: string) => string) {
  switch (type) {
    case 'topup':
      return t('requestTopup');
    case 'commission':
      return t('transactionCommission');
    case 'refund':
      return t('transactionRefund');
    case 'adjustment':
      return t('transactionAdjustment');
    case 'booking_credit':
      return t('transactionCredit');
    default:
      return t('transactionDebit');
  }
}

export default function Wallet() {
  const { t } = useTranslation();
  const { session } = useAuth();
  const [balance, setBalance] = useState<number | null>(null);
  const [transactions, setTransactions] = useState<WalletTransaction[]>([]);
  const [freeAcceptedJobs, setFreeAcceptedJobs] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [topupSettings, setTopupSettings] = useState<TopupSettings | null>(null);
  const [topupRequest, setTopupRequest] = useState<TopupRequest | null>(null);
  const [topupAmount, setTopupAmount] = useState<number>(100);
  const [receipt, setReceipt] = useState<{ uri: string; base64?: string } | null>(null);
  const [topupBusy, setTopupBusy] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    if (!supabase || !session) {
      setError(t('walletUnavailable'));
      setLoading(false);
      return;
    }

    try {
      const [walletResult, transactionsResult, commissionsResult, topupRequestResult] =
        await Promise.all([
          supabase
            .from('wallet_accounts')
            .select('balance')
            .eq('profile_id', session.user.id)
            .single(),
          supabase
            .from('wallet_transactions')
            .select('id, type, amount, balance_after, reference, created_at')
            .eq('wallet_account_id', session.user.id)
            .order('created_at', { ascending: false })
            .limit(50),
          supabase
            .from('commissions')
            .select('id, bookings!inner(hrayfi_profile_id)')
            .eq('free_job', true)
            .eq('status', 'settled')
            .eq('bookings.hrayfi_profile_id', session.user.id),
          supabase
            .from('wallet_topup_requests')
            .select('id, amount, reference, status')
            .eq('hrayfi_profile_id', session.user.id)
            .in('status', ['awaiting_payment', 'payment_proof_submitted', 'under_verification', 'more_information_required'])
            .order('created_at', { ascending: false })
            .limit(1)
            .maybeSingle(),
        ]);
      const { data: topupSettingsData, error: topupSettingsError } =
        await supabase.rpc('wallet_topup_settings_for_hrayfi', {
          p_request_id: topupRequestResult.data?.id ?? null,
        });

      const queryError =
        walletResult.error ??
        transactionsResult.error ??
        commissionsResult.error ??
        topupRequestResult.error ??
        topupSettingsError;
      if (queryError) {
        setError(queryError.message);
        return;
      }

      setBalance(Number(walletResult.data.balance));
      setTransactions(
        (transactionsResult.data ?? []).map((item) => ({
          id: item.id,
          type: item.type,
          amount: Number(item.amount),
          balanceAfter: Number(item.balance_after),
          reference: item.reference,
          createdAt: item.created_at,
        })),
      );
      setFreeAcceptedJobs(commissionsResult.data?.length ?? 0);
      if (topupSettingsData) {
        setTopupSettings({
          enabled: topupSettingsData.enabled,
          conversionRate: Number(topupSettingsData.conversion_rate_dh),
          minAmount: Number(topupSettingsData.min_amount),
          maxAmount: Number(topupSettingsData.max_amount),
          presetAmounts: Array.isArray(topupSettingsData.preset_amounts)
            ? topupSettingsData.preset_amounts.map((amount: number) => Number(amount))
            : [50, 100, 200, 300, 500],
          beneficiaryName: topupSettingsData.beneficiary_name ?? null,
          bankName: topupSettingsData.bank_name ?? null,
          branch: topupSettingsData.branch ?? null,
          rib: topupSettingsData.rib ?? null,
          iban: topupSettingsData.iban ?? null,
          swift: topupSettingsData.swift ?? null,
          instructions: topupSettingsData.instructions ?? null,
        });
        setTopupAmount(
          topupSettingsData.preset_amounts?.[1] ??
            topupSettingsData.min_amount ??
            100,
        );
      } else {
        setTopupSettings(null);
      }
      if (topupRequestResult.data) {
        setTopupRequest({
          id: topupRequestResult.data.id,
          amount: Number(topupRequestResult.data.amount),
          reference: topupRequestResult.data.reference,
          status: topupRequestResult.data.status,
        });
      } else {
        setTopupRequest(null);
      }
    } catch (loadError) {
      setError(
        loadError instanceof Error ? loadError.message : t('unknownError'),
      );
    } finally {
      setLoading(false);
    }
  }, [session, t]);

  useEffect(() => {
    void load();
  }, [load]);

  const createTopup = async () => {
    if (!supabase) return;
    setTopupBusy(true);
    setError(null);
    const { data, error: rpcError } = await supabase.rpc(
      'create_wallet_topup_request',
      { p_amount: topupAmount },
    );
    if (rpcError) setError(rpcError.message);
    else if (data) {
      setTopupRequest({
        id: data.id,
        amount: Number(data.amount),
        reference: data.reference,
        status: data.status,
      });
      await load();
    }
    setTopupBusy(false);
  };

  const pickReceipt = async () => {
    setError(null);
    const options = await Promise.all([
      ImagePicker.requestCameraPermissionsAsync(),
      ImagePicker.requestMediaLibraryPermissionsAsync(),
    ]);
    if (!options[0].granted && !options[1].granted) {
      setError(t('cameraPermissionRequired'));
      return;
    }
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      quality: 0.8,
      allowsEditing: false,
      base64: true,
    });
    if (!result.canceled && result.assets[0]) {
      setReceipt({
        uri: result.assets[0].uri,
        base64: result.assets[0].base64,
      });
    }
  };

  const submitReceipt = async () => {
    if (!supabase || !session || !topupRequest || !receipt?.base64) return;
    setTopupBusy(true);
    setError(null);
    try {
      const binary = globalThis.atob(receipt.base64);
      const bytes = new Uint8Array(binary.length);
      for (let index = 0; index < binary.length; index += 1) {
        bytes[index] = binary.charCodeAt(index);
      }
      const path = `${session.user.id}/topups/${topupRequest.id}.jpg`;
      const upload = await supabase.storage
        .from('wallet-topup-receipts')
        .upload(path, bytes.buffer, {
          contentType: 'image/jpeg',
          upsert: false,
        });
      if (upload.error) throw upload.error;

      const { error: updateError } = await supabase.rpc(
        'submit_wallet_topup_receipt',
        {
          p_request_id: topupRequest.id,
          p_receipt_storage_path: path,
        },
      );
      if (updateError) throw updateError;
      setTopupRequest({ ...topupRequest, status: 'payment_proof_submitted' });
      setReceipt(null);
    } catch (submitError) {
      setError(
        submitError instanceof Error
          ? submitError.message
          : t('unknownError'),
      );
    } finally {
      setTopupBusy(false);
    }
  };

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
        <AppText style={styles.title}>{t('wallet')}</AppText>
        {loading ? (
          <Card>
            <AppText style={styles.detail}>{t('loading')}</AppText>
          </Card>
        ) : error ? (
          <Card>
            <Badge label={t('error')} tone="danger" />
            <AppText style={styles.detail}>{error}</AppText>
            <Button
              label={t('retry')}
              variant="secondary"
              onPress={load}
              style={styles.retry}
            />
          </Card>
        ) : (
          <>
            <Card style={styles.balanceCard}>
              <AppText style={styles.sectionTitle}>{t('walletBalance')}</AppText>
              <AppText style={styles.balance}>
                {balance?.toFixed(2) ?? '0.00'} {t('creditUnit')}
              </AppText>
            </Card>
            <Card style={styles.freeJobsCard}>
              <AppText style={styles.sectionTitle}>{t('freeAcceptedJobs')}</AppText>
              <AppText style={styles.balance}>{freeAcceptedJobs} / 2</AppText>
            </Card>
            {topupSettings?.enabled ? (
              <Card style={styles.topupCard}>
                <AppText style={styles.sectionTitle}>{t('requestTopup')}</AppText>
                {!topupRequest ? (
                  <>
                    <AppText style={styles.detail}>{t('topupAmounts')}</AppText>
                    <View style={styles.amounts}>
                      {topupSettings.presetAmounts
                        .filter(
                          (amount) =>
                            amount >= topupSettings.minAmount &&
                            amount <= topupSettings.maxAmount,
                        )
                        .map((amount) => (
                          <Pressable
                            key={amount}
                            onPress={() => setTopupAmount(amount)}
                            style={[
                              styles.amountChoice,
                              topupAmount === amount &&
                                styles.amountChoiceSelected,
                            ]}
                          >
                            <AppText
                              style={[
                                styles.amountChoiceText,
                                topupAmount === amount &&
                                  styles.amountChoiceTextSelected,
                              ]}
                            >
                              {amount} DH
                            </AppText>
                          </Pressable>
                        ))}
                    </View>
                    <Button
                      label={topupBusy ? t('loading') : t('requestTopup')}
                      onPress={createTopup}
                      disabled={topupBusy}
                      style={{ marginTop: spacing.md }}
                    />
                  </>
                ) : (
                  <>
                    <AppText style={styles.detail}>
                      {topupRequest.amount.toFixed(2)} DH
                    </AppText>
                    <AppText style={styles.detail}>
                      {t('topupReference')}: {topupRequest.reference}
                    </AppText>
                    <AppText style={styles.detail}>
                      {topupSettings.beneficiaryName
                        ? `${topupSettings.beneficiaryName}`
                        : ''}
                      {topupSettings.bankName
                        ? ` · ${topupSettings.bankName}`
                        : ''}
                      {topupSettings.branch
                        ? ` · ${topupSettings.branch}`
                        : ''}
                    </AppText>
                    {topupSettings.iban ? (
                      <AppText style={styles.detail}>IBAN: {topupSettings.iban}</AppText>
                    ) : null}
                    {topupSettings.rib ? (
                      <AppText style={styles.detail}>RIB: {topupSettings.rib}</AppText>
                    ) : null}
                    {topupSettings.swift ? (
                      <AppText style={styles.detail}>SWIFT: {topupSettings.swift}</AppText>
                    ) : null}
                    {topupSettings.instructions ? (
                      <AppText style={styles.detail}>
                        {topupSettings.instructions}
                      </AppText>
                    ) : null}
                    {receipt ? (
                      <Image source={{ uri: receipt.uri }} style={styles.receiptPreview} />
                    ) : null}
                    {topupRequest.status === 'awaiting_payment' ||
                    topupRequest.status === 'more_information_required' ? (
                      <>
                        <Button
                          label={receipt ? t('retakePhoto') : t('onboardingAddPhoto')}
                          variant="secondary"
                          onPress={pickReceipt}
                          style={{ marginTop: spacing.md }}
                        />
                        {receipt ? (
                          <Button
                            label={topupBusy ? t('loading') : t('submitApplication')}
                            onPress={submitReceipt}
                            disabled={topupBusy}
                            style={{ marginTop: spacing.sm }}
                          />
                        ) : null}
                      </>
                    ) : (
                      <AppText style={styles.detail}>
                        وصلنا وصل التحويل وكنراجعوه.
                      </AppText>
                    )}
                  </>
                )}
              </Card>
            ) : null}
            <AppText style={styles.sectionHeading}>{t('walletHistory')}</AppText>
            {transactions.length === 0 ? (
              <Card>
                <AppText style={styles.detail}>{t('noTransactions')}</AppText>
              </Card>
            ) : (
              transactions.map((transaction) => (
                <Card key={transaction.id} style={styles.transaction}>
                  <View style={styles.transactionHeader}>
                    <AppText style={styles.transactionTitle}>
                      {getTransactionLabel(transaction.type, t)}
                    </AppText>
                    <AppText
                      style={[
                        styles.amount,
                        transaction.amount > 0 && styles.positive,
                      ]}
                    >
                      {transaction.amount > 0 ? '+' : ''}
                      {transaction.amount.toFixed(2)} {t('creditUnit')}
                    </AppText>
                  </View>
                  <AppText style={styles.detail}>
                    {new Date(transaction.createdAt).toLocaleString()}
                  </AppText>
                  {transaction.reference ? (
                    <AppText style={styles.detail}>
                      {t('reference')}: {transaction.reference}
                    </AppText>
                  ) : null}
                  <AppText style={styles.detail}>
                    {t('balanceAfter')}: {transaction.balanceAfter.toFixed(2)}{' '}
                    {t('creditUnit')}
                  </AppText>
                </Card>
              ))
            )}
          </>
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
    marginBottom: spacing.lg,
  },
  balanceCard: { marginBottom: spacing.md },
  freeJobsCard: { marginBottom: spacing.lg },
  topupCard: { marginBottom: spacing.lg },
  amounts: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: spacing.sm,
    marginTop: spacing.sm,
  },
  amountChoice: {
    minHeight: 44,
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 14,
    paddingHorizontal: spacing.md,
    backgroundColor: colors.creamLight,
  },
  amountChoiceSelected: {
    backgroundColor: colors.forest,
    borderColor: colors.forest,
  },
  amountChoiceText: { color: colors.forest, fontWeight: '800' },
  amountChoiceTextSelected: { color: colors.white },
  receiptPreview: {
    width: '100%',
    height: 220,
    marginTop: spacing.md,
    borderRadius: 14,
  },
  sectionTitle: { color: colors.forestDark, fontWeight: '800', fontSize: 16 },
  sectionHeading: {
    color: colors.forestDark,
    fontWeight: '800',
    fontSize: 20,
    marginBottom: spacing.md,
  },
  balance: {
    color: colors.forest,
    fontSize: 28,
    fontWeight: '800',
    marginTop: spacing.sm,
  },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.xs },
  retry: { marginTop: spacing.md },
  transaction: { marginBottom: spacing.sm },
  transactionHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    gap: spacing.sm,
  },
  transactionTitle: { color: colors.forestDark, fontWeight: '700', flexShrink: 1 },
  amount: { color: colors.danger, fontWeight: '800' },
  positive: { color: colors.forest },
});
