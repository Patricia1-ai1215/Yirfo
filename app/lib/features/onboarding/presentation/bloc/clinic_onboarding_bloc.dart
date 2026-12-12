import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/onboarded_clinic.dart';
import '../../domain/usecases/onboard_clinic.dart';

enum OnboardingStatus { idle, loading, success, failure }

sealed class ClinicOnboardingEvent extends Equatable {
  const ClinicOnboardingEvent();
  @override
  List<Object?> get props => [];
}

final class ClinicOnboardingSubmitted extends ClinicOnboardingEvent {
  const ClinicOnboardingSubmitted({
    required this.clinicName,
    required this.city,
    required this.address,
    this.phone,
    required this.adminName,
    required this.email,
    required this.password,
    required this.confirmPassword,
  });

  final String clinicName;
  final String city;
  final String address;
  final String? phone;
  final String adminName;
  final String email;
  final String password;
  final String confirmPassword;

  @override
  List<Object?> get props => [
    clinicName,
    city,
    address,
    phone,
    adminName,
    email,
    password,
    confirmPassword,
  ];
}

class ClinicOnboardingState extends Equatable {
  const ClinicOnboardingState({
    this.status = OnboardingStatus.idle,
    this.clinic,
    this.error,
  });

  final OnboardingStatus status;
  final OnboardedClinic? clinic;
  final String? error;

  ClinicOnboardingState copyWith({
    OnboardingStatus? status,
    OnboardedClinic? clinic,
    String? error,
    bool clearError = false,
  }) => ClinicOnboardingState(
    status: status ?? this.status,
    clinic: clinic ?? this.clinic,
    error: clearError ? null : error ?? this.error,
  );

  @override
  List<Object?> get props => [status, clinic, error];
}

class ClinicOnboardingBloc
    extends Bloc<ClinicOnboardingEvent, ClinicOnboardingState> {
  ClinicOnboardingBloc(this._onboardClinic)
    : super(const ClinicOnboardingState()) {
    on<ClinicOnboardingSubmitted>(_onSubmitted);
  }

  final OnboardClinic _onboardClinic;

  Future<void> _onSubmitted(
    ClinicOnboardingSubmitted event,
    Emitter<ClinicOnboardingState> emit,
  ) async {
    if (state.status == OnboardingStatus.loading) return;
    emit(state.copyWith(status: OnboardingStatus.loading, clearError: true));
    final result = await _onboardClinic(
      clinicName: event.clinicName,
      city: event.city,
      address: event.address,
      phone: event.phone,
      adminName: event.adminName,
      email: event.email,
      password: event.password,
      confirmPassword: event.confirmPassword,
    );
    switch (result) {
      case Success<OnboardedClinic>(:final value):
        emit(state.copyWith(status: OnboardingStatus.success, clinic: value));
      case Failed<OnboardedClinic>(:final failure):
        emit(
          state.copyWith(
            status: OnboardingStatus.failure,
            error: failure.message,
          ),
        );
    }
  }
}
