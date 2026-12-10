import corporate_onboarding_poc.plm;

# Step 1: BIAN Party Lifecycle Management — Initiate.
function registerParty(plm:PartyRelationshipAdministrativePlan payload)
        returns plm:PartyRelationshipAdministrativePlan|error {
    return plmClient->/PartyLifecycleManagement/Initiate.post(payload);
}