# 🏥 Health Connect - System Context Flow Diagram

## 📊 Overview
This document provides a comprehensive visual representation of the Health Connect hospital management system, showing how different actors interact with the platform and how data flows through the system.

---

## 🎯 High-Level Context Diagram (Level 0)

```mermaid
graph TB
    subgraph "External Entities"
        Patient[👤 Patient]
        Hospital[🏥 Hospital Admin]
        Doctor[👨‍⚕️ Doctor]
        Admin[🔐 System Administrator]
    end
    
    HealthConnect((🏥 Health Connect<br/>Central Platform))
    
    subgraph "External Systems"
        Firebase[🔥 Firebase<br/>Authentication & Database]
        Maps[🗺️ Google Maps API]
        Notification[📱 Push Notification Service]
    end
    
    Patient -->|Book Appointments| HealthConnect
    Patient -->|View Records| HealthConnect
    Patient -->|Search Hospitals| HealthConnect
    
    Hospital -->|Manage Patients| HealthConnect
    Hospital -->|Add Doctors| HealthConnect
    Hospital -->|View Appointments| HealthConnect
    
    Doctor -->|View Schedule| HealthConnect
    Doctor -->|Update Availability| HealthConnect
    
    Admin -->|Verify Hospitals| HealthConnect
    Admin -->|Monitor System| HealthConnect
    
    HealthConnect -->|Auth & Data Storage| Firebase
    HealthConnect -->|Location Services| Maps
    HealthConnect -->|Alerts & Reminders| Notification
```

---

## 🔄 Detailed Data Flow Diagram (Level 1)

### 1️⃣ Patient Module Flow

```mermaid
flowchart LR
    P[Patient] -->|1. Register/Login| Auth[Authentication]
    Auth -->|2. Verify Credentials| FB[Firebase Auth]
    FB -->|3. Return User Data| Profile[Patient Profile]
    
    Profile -->|4. Search| SearchDoc[Find Doctor]
    Profile -->|5. Browse| BrowseHosp[Browse Hospitals]
    Profile -->|6. Book| BookAppt[Book Appointment]
    
    SearchDoc -->|7. Query| DocDB[(Doctors DB)]
    BrowseHosp -->|8. Query| HospDB[(Hospitals DB)]
    BookAppt -->|9. Create Record| ApptDB[(Appointments DB)]
    
    BookAppt -->|10. Trigger| Notify[Send Notification]
    Notify -->|11. Alert| Hospital[Hospital System]
```

**Data Stores:**
- `patients` - Patient profiles and medical history
- `appointments` - Booking records
- `hospitals` - Hospital information and locations
- `doctors` - Doctor profiles and schedules

---

### 2️⃣ Hospital Module Flow

```mermaid
flowchart TD
    H[Hospital Admin] -->|1. Login| Auth[Hospital Auth]
    Auth -->|2. Verify| FBAdmin[Firebase Admin Check]
    FBAdmin -->|3. Access Dashboard| Dashboard[Hospital Dashboard]
    
    Dashboard -->|4a. Add Patient| AddPt[Add Patient Page]
    Dashboard -->|4b. Manage Doctors| MngDoc[Manage Doctors]
    Dashboard -->|4c. View Appointments| ViewAppt[Appointments List]
    Dashboard -->|4d. Radiology| Rad[Radiology Module]
    
    AddPt -->|5. Save| PtDB[(Patients Collection)]
    MngDoc -->|6. Create Doctor| DocAuth[Create Doctor Account]
    DocAuth -->|7. Store| DocDB[(Doctors Collection)]
    
    ViewAppt -->|8. Query| ApptQuery[Appointment Query]
    ApptQuery -->|9. Return| ApptList[Display Appointments]
    
    Rad -->|10. Assign| RadAssign[Radiology Assignment]
    RadAssign -->|11. Book| RadBook[Radiology Booking]
```

**Key Operations:**
- **Patient Management**: Add, view, update patient records
- **Doctor Management**: Add doctors, manage schedules, activate/deactivate
- **Appointment Tracking**: View all hospital appointments
- **Radiology**: Assign scans, manage bookings, configure schedules

---

### 3️⃣ Doctor Module Flow

```mermaid
flowchart LR
    D[Doctor] -->|1. Login| DocAuth[Doctor Authentication]
    DocAuth -->|2. Verify Status| StatusCheck[Account Status Check]
    StatusCheck -->|3. Active?| Yes{Status = Active?}
    Yes -->|Yes| DocDash[Doctor Dashboard]
    Yes -->|No| Blocked[Access Denied]
    
    DocDash -->|4. View| Schedule[My Schedule]
    DocDash -->|5. Configure| TimeSlots[Time Slot Settings]
    DocDash -->|6. View| MyAppts[My Appointments]
    
    Schedule -->|7. Set Availability| Avail[Availability Matrix]
    Avail -->|8. Store| SchedDB[(Schedule Collection)]
    
    TimeSlots -->|9. Define| Slots[Available Slots]
    Slots -->|10. Save| SlotDB[(Time Slots Collection)]
```

**Doctor Capabilities:**
- View appointment schedule
- Configure available days/times
- Define time slot patterns
- Accept/reject appointments (future feature)

---

### 4️⃣ Admin Module Flow

```mermaid
flowchart TD
    A[System Admin] -->|1. Login| AdminAuth[Admin Authentication]
    AdminAuth -->|2. Verify Role| RoleCheck[Role Verification]
    RoleCheck -->|3. Access| AdminDash[Admin Dashboard]
    
    AdminDash -->|4a. Overview| Stats[System Statistics]
    AdminDash -->|4b. Pending Requests| PendReq[Hospital Requests]
    AdminDash -->|4c. Approved| ApprovedHosp[Approved Hospitals]
    
    PendReq -->|5. Review| HospDetails[Hospital Details]
    HospDetails -->|6. Approve| ApproveAction[Grant Access]
    HospDetails -->|7. Reject| RejectAction[Deny Request]
    
    ApproveAction -->|8. Update| HospStatus[Hospital Status = Approved]
    HospStatus -->|9. Notify| HospitalNotify[Send Approval Email]
```

**Admin Responsibilities:**
- Verify new hospital registrations
- Monitor system health and usage
- Manage access permissions
- Oversee SmartCare plan assignments

---

## 🔗 Entity Relationship Diagram

```mermaid
erDiagram
    USERS ||--o{ PATIENTS : "can be"
    USERS ||--o{ HOSPITALS : "can be"
    USERS ||--o{ DOCTORS : "can be"
    USERS ||--o{ ADMINS : "can be"
    
    HOSPITALS ||--|{ DOCTORS : "employs"
    HOSPITALS ||--|{ PATIENT_RECORDS : "maintains"
    HOSPITALS ||--|{ APPOINTMENTS : "hosts"
    
    DOCTORS ||--|{ SCHEDULES : "has"
    DOCTORS ||--|{ TIME_SLOTS : "defines"
    DOCTORS ||--|{ APPOINTMENTS : "attends"
    
    PATIENTS ||--|{ PATIENT_RECORDS : "owns"
    PATIENTS ||--|{ APPOINTMENTS : "books"
    PATIENTS ||--|{ TREATMENTS : "receives"
    PATIENTS ||--|{ SMARTCARE_PLANS : "subscribed to"
    
    APPOINTMENTS }|--|| DOCTORS : "with"
    APPOINTMENTS }|--|| HOSPITALS : "at"
    APPOINTMENTS }|--|| PATIENTS : "for"
    
    RADIOLOGY_APPOINTMENTS }|--|| HOSPITALS : "at"
    RADIOLOGY_APPOINTMENTS }|--|| PATIENTS : "for"
    
    SMARTCARE_PLANS ||--|{ AI_RECOMMENDATIONS : "generates"
    
    USERS {
        string uid PK
        string email
        string role
        timestamp createdAt
    }
    
    PATIENTS {
        string patientId PK
        string userId FK
        string name
        int age
        string gender
        string bloodGroup
    }
    
    HOSPITALS {
        string hospitalId PK
        string userId FK
        string hospitalName
        string address
        geopoint location
        bool approved
    }
    
    DOCTORS {
        string doctorId PK
        string userId FK
        string hospitalId FK
        string name
        string specialization
        string consultationFee
        string status
    }
    
    APPOINTMENTS {
        string appointmentId PK
        string patientId FK
        string doctorId FK
        string hospitalId FK
        date appointmentDate
        string appointmentTime
        string status
    }
```

---

## 📱 User Journey Maps

### Patient Journey: Book an Appointment

```mermaid
journey
    title Patient Booking Flow
    section Registration
      Sign Up: 5: Patient
      Verify Email: 4: Patient
      Complete Profile: 5: Patient
    section Search
      Search Doctors: 5: Patient
      Filter by Specialty: 4: Patient
      View Hospital Info: 4: Patient
    section Booking
      Select Date: 5: Patient
      Choose Time Slot: 5: Patient
      Confirm Booking: 5: Patient
      Receive Confirmation: 5: System
    section Post-Booking
      View Appointment: 5: Patient
      Get Reminder: 5: System
      Attend Visit: 5: Patient
```

---

### Hospital Admin Journey: Add a Doctor

```mermaid
journey
    title Hospital Adding Doctor Flow
    section Navigation
      Login: 5: Hospital Admin
      Go to Dashboard: 5: Hospital Admin
      Select Manage Doctors: 5: Hospital Admin
    section Creation
      Click Add Doctor: 5: Hospital Admin
      Fill Doctor Details: 4: Hospital Admin
      Set Consultation Fee: 4: Hospital Admin
      Create Credentials: 4: Hospital Admin
    section Configuration
      Doctor Appears in List: 5: System
      Configure Schedule: 3: Doctor
      Set Time Slots: 3: Doctor
      Ready for Bookings: 5: System
```

---

## 🔄 Key Process Flows

### Appointment Booking Process

```mermaid
sequenceDiagram
    participant P as Patient
    participant UI as Patient App
    participant FS as Firestore
    participant Notif as Notification Service
    participant H as Hospital System
    
    P->>UI: Select Doctor & Date
    UI->>FS: Query Available Slots
    FS-->>UI: Return Available Slots
    P->>UI: Choose Time Slot
    UI->>FS: Check Slot Availability
    FS-->>UI: Slot Still Available
    UI->>FS: Create Appointment Record
    FS-->>UI: Success
    UI->>Notif: Send Confirmation
    Notif->>P: Push Notification
    Notif->>H: Email Alert
    UI->>P: Show Confirmation Screen
```

---

### Hospital Approval Process

```mermaid
sequenceDiagram
    participant H as Hospital
    participant A as Admin Panel
    participant FS as Firestore
    participant E as Email Service
    
    H->>A: Submit Registration
    A->>FS: Store as Pending
    FS-->>A: Pending Request Created
    A->>H: Show Submission Confirmation
    
    Note over A: Admin Reviews Later
    
    A->>FS: Fetch Pending Requests
    FS-->>A: Return Request List
    A->>FS: Review Hospital Details
    A->>FS: Update Status = Approved
    FS->>H: Grant Access
    A->>E: Send Approval Email
    E->>H: Welcome Email
```

---

## 🗂️ Data Flow Patterns

### Read Operations (Query Flow)

```mermaid
graph LR
    A[User Action] --> B{Data Type?}
    B -->|Patient Data| C[patients Collection]
    B -->|Hospital Data| D[hospitals Collection]
    B -->|Doctor Data| E[doctors Collection]
    B -->|Appointment Data| F[appointments Collection]
    
    C --> G[StreamBuilder]
    D --> G
    E --> G
    F --> G
    
    G --> H[Real-time UI Update]
```

### Write Operations (Update Flow)

```mermaid
graph TD
    A[User Input] --> B[Form Validation]
    B --> C{Valid?}
    C -->|No| D[Show Errors]
    C -->|Yes| E[Prepare Data Object]
    E --> F{Operation Type?}
    F -->|Create| G[add()]
    F -->|Update| H[update()]
    F -->|Delete| I[delete()]
    
    G --> J[Firebase Firestore]
    H --> J
    I --> J
    
    J --> K{Success?}
    K -->|Yes| L[Show Success Message]
    K -->|No| M[Show Error Message]
```

---

## 🔐 Security Flow

### Authentication & Authorization

```mermaid
flowchart TD
    U[User] -->|Enter Credentials| Login[Login Screen]
    Login -->|Submit| FA[Firebase Auth]
    FA -->|Verify| DB[User Database]
    DB -->|Return| Result{Valid?}
    
    Result -->|Yes| Role[Get User Role]
    Result -->|No| Error[Show Error]
    
    Role -->|patient| PH[Patient Home]
    Role -->|hospital| HH[Hospital Dashboard]
    Role -->|doctor| DH[Doctor Dashboard]
    Role -->|admin| AH[Admin Dashboard]
    
    PH -->|Every Action| Check1{Session Valid?}
    HH -->|Every Action| Check2{Session Valid?}
    DH -->|Every Action| Check3{Session Valid?}
    AH -->|Every Action| Check4{Session Valid?}
    
    Check1 -->|No| Logout1[Force Logout]
    Check2 -->|No| Logout2[Force Logout]
    Check3 -->|No| Logout3[Force Logout]
    Check4 -->|No| Logout4[Force Logout]
```

---

## 📊 System Architecture Overview

```mermaid
graph TB
    subgraph "Client Layer"
        Mobile[📱 Flutter Mobile App]
        Web[🌐 Future Web App]
    end
    
    subgraph "Business Logic Layer"
        PatientModule[Patient Module]
        HospitalModule[Hospital Module]
        DoctorModule[Doctor Module]
        AdminModule[Admin Module]
    end
    
    subgraph "Data Layer"
        FirebaseAuth[🔐 Firebase Auth]
        Firestore[📊 Cloud Firestore]
        Storage[💾 Firebase Storage]
    end
    
    subgraph "External Services"
        GoogleMaps[🗺️ Google Maps]
        PushNotif[📬 Push Notifications]
        EmailService[📧 Email Service]
    end
    
    Mobile --> PatientModule
    Mobile --> HospitalModule
    Mobile --> DoctorModule
    
    Web --> AdminModule
    
    PatientModule --> FirebaseAuth
    HospitalModule --> FirebaseAuth
    DoctorModule --> FirebaseAuth
    
    PatientModule --> Firestore
    HospitalModule --> Firestore
    DoctorModule --> Firestore
    
    PatientModule --> GoogleMaps
    HospitalModule --> EmailService
    AdminModule --> PushNotif
```

---

## 🎯 Key Metrics & Monitoring Points

```mermaid
graph LR
    subgraph "Performance Metrics"
        A[API Response Time]
        B[Database Query Speed]
        C[UI Render Time]
    end
    
    subgraph "Business Metrics"
        D[Daily Active Users]
        E[Appointments Booked]
        F[Hospitals Onboarded]
    end
    
    subgraph "System Health"
        G[Error Rate]
        Downtime
        I[Storage Usage]
    end
    
    A --> Analytics[Analytics Dashboard]
    B --> Analytics
    C --> Analytics
    
    D --> Analytics
    E --> Analytics
    F --> Analytics
    
    G --> Alerts[Alert System]
    H --> Alerts
    I --> Alerts
```

---

## 📝 Legend

| Symbol | Meaning |
|--------|---------|
| 👤 | External Entity (User) |
| 🏥 | System/Process |
| 📊 | Data Store |
| ➡️ | Data Flow |
| 🔐 | Security Boundary |
| 🗺️ | External Service |

---

## 🔮 Future Enhancements

1. **Telemedicine Integration** - Video consultations
2. **E-Prescription System** - Digital prescription generation
3. **Lab Results Integration** - Direct lab report uploads
4. **Insurance Claims** - Automated claim processing
5. **Health Analytics** - Predictive health insights
6. **Multi-language Support** - Regional language interfaces

---

**Document Version**: 1.0  
**Last Updated**: March 27, 2026  
**System**: Health Connect Hospital Management Platform
