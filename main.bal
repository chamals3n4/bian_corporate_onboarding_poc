import ballerina/io;
import corporate_onboarding_poc.plm;

public function main() {
    plm:PartyRelationshipAdministrativePlan plan = {
        PartyReference: {
            PartyName: {Name: "ABC Pvt Ltd"},
            PartyType: "Organisation",
            PartyIdentification: {
                PartyIdentificationType: "Registrationauthorityidentification",
                PartyIdentification: {IdentifierValue: "PV12345"}
            }
        }
    };

    io:println(plan.toJsonString());
}
