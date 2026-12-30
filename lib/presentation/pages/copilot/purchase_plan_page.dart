import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../domain/entities/planned_purchase.dart';
import '../../../app/di.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../bloc/copilot/copilot_bloc.dart';
import '../../bloc/copilot/copilot_state.dart';
import '../../bloc/transaction_bloc.dart';
import 'widgets/purchase_plan_view.dart';

/// The savings plan for one purchase, reached as `/purchases/:id`.
///
/// Takes the id and finds the purchase itself, so the route survives a deep
/// link and does not depend on the caller holding the entity
/// (CLAUDE.md §11).
class PurchasePlanPage extends StatelessWidget {
  const PurchasePlanPage({super.key, required this.purchaseId});

  final String purchaseId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CopilotBloc>(
      create: (context) => CopilotBloc(
        transactionBloc: context.read<TransactionBloc>(),
        chatRepository: di(),
        copilotRepository: di(),
        authRepository: di(),
      ),
      child: BlocBuilder<CopilotBloc, CopilotState>(
        builder: (context, state) {
          if (state is! CopilotLoaded) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppColors.neon),
              ),
            );
          }

          PlannedPurchase? match;
          for (final purchase in state.purchases) {
            if (purchase.id == purchaseId) {
              match = purchase;
              break;
            }
          }

          if (match == null) {
            return Scaffold(
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                leading: const PennyBackButton(),
              ),
              body: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'That plan is no longer here.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }

          return PurchasePlanView(purchase: match);
        },
      ),
    );
  }
}
