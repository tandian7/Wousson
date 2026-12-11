import {
  type LegalDocument,
  PADDLE_BUYER_TERMS,
  PHONE_DISPLAY,
  PUBLISHER,
  REFUND_PATH,
  UPDATED_BILLING,
  UPDATED_PRIVACY,
} from '../legal';

/**
 * The legal documents, in English.
 *
 * A TRANSLATION, NOT THE REFERENCE. The French text in `../legal.ts` is the
 * one provided by the publisher and the only one that is binding; each page
 * says so at the top. Same documents, slugs and sections as the French.
 */

const UPDATED = '2026-08-31';
const CONTACT = PUBLISHER.email;

export const PUBLISHER_PLACE = 'Koundara, Republic of Guinea';

export const LEGAL_DOCUMENTS: readonly LegalDocument[] = [
  // -------------------------------------------------------------------
  {
    slug: 'mentions-legales',
    title: 'Legal notice',
    updated: UPDATED_BILLING,
    intro:
      'This page identifies the publisher of the Wousson website and sets ' +
      'out the main information about the service.',
    articles: [
      {
        title: 'Website publisher',
        blocks: [
          {
            kind: 'facts',
            items: [
              { term: 'Name', value: 'Badiar Tech' },
              { term: 'Registered office', value: PUBLISHER_PLACE },
              { term: 'Email address', value: CONTACT },
              { term: 'Phone and WhatsApp', value: PHONE_DISPLAY },
            ],
          },
          {
            kind: 'text',
            text:
              'Badiar Tech is a private company based in the Republic of ' +
              'Guinea and the publisher of Wousson, a SaaS solution for ' +
              'managing poultry farms.',
          },
        ],
      },
      {
        title: 'Hosting',
        blocks: [
          {
            kind: 'text',
            text:
              'The public website and the app are hosted by Cloudflare ' +
              'Pages, a service of Cloudflare, Inc., 101 Townsend Street, ' +
              'San Francisco, CA 94107, United States.',
          },
          {
            kind: 'text',
            text:
              'The Wousson app and its data rely in particular on Supabase ' +
              'for the database, authentication, storage and the services ' +
              'needed to run the platform.',
          },
          {
            kind: 'text',
            text:
              'Information on the regions and precise details of the ' +
              'hosting infrastructure may be added at a later date.',
          },
        ],
      },
      {
        title: 'Intellectual property',
        blocks: [
          {
            kind: 'text',
            text:
              'The texts, graphic design, logo, the Wousson name, the ' +
              'interfaces, the software and the visual identity elements on ' +
              'this website and in the app belong to Badiar Tech or are used ' +
              'with the permission of their owners.',
          },
          {
            kind: 'text',
            text:
              'Any reproduction or use, in whole or in part, without prior ' +
              'permission is prohibited.',
          },
        ],
      },
      {
        title: 'Third-party services',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson uses certain services provided by third parties to ' +
              'operate, in particular hosting, authentication, storage, the ' +
              'database and sending electronic communications.',
          },
          {
            kind: 'text',
            text:
              'The use of these services does not constitute an affiliation ' +
              'with Badiar Tech beyond their technical role.',
          },
        ],
      },
      {
        title: 'Personal data',
        blocks: [
          {
            kind: 'text',
            text:
              'The processing of personal data used in Wousson is described ' +
              'in our privacy policy.',
          },
          {
            kind: 'text',
            text:
              'The rules that apply to using the service are set out in our ' +
              'terms of use.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              `For any question about Wousson or Badiar Tech: ${CONTACT}, ` +
              `or ${PHONE_DISPLAY} by phone or WhatsApp.`,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'confidentialite',
    title: 'Privacy policy',
    updated: UPDATED_PRIVACY,
    intro:
      'Wousson only collects the information needed to create accounts, run ' +
      'the service and manage farms. This page explains what information is ' +
      'collected, why, and how it is protected.',
    articles: [
      {
        title: 'Data controller',
        blocks: [
          {
            kind: 'text',
            text:
              'The data controller is Badiar Tech, whose registered office ' +
              'is in Koundara, Republic of Guinea.',
          },
          {
            kind: 'text',
            text: `Contact for any question about your data: ${CONTACT}`,
          },
        ],
      },
      {
        title: 'Data we collect',
        blocks: [
          {
            kind: 'text',
            text: 'Depending on how you use Wousson, we may collect:',
          },
          {
            kind: 'list',
            items: [
              'First and last name',
              'Email address',
              'Phone number, when provided',
              'Information about your organisation',
              'Information about your farms',
              'Data entered as part of the farm’s activity',
              'History of actions carried out in the service',
              'Technical information needed to run and secure the service',
            ],
          },
          {
            kind: 'text',
            text:
              'Activity data may concern, in particular, the flock, deaths, ' +
              'egg production, feed, sales and expenses.',
          },
          {
            kind: 'text',
            text:
              'We do not ask you for data that is not needed for Wousson to ' +
              'work.',
          },
        ],
      },
      {
        title: 'Why we use your data',
        blocks: [
          {
            kind: 'text',
            text: 'Each piece of data collected serves a specific purpose:',
          },
          {
            kind: 'list',
            items: [
              'Managing your account: creating your account and letting you ' +
                'access Wousson.',
              'Managing your organisation and your farms: letting authorised ' +
                'users access their organisation’s data.',
              'Providing the service: saving the data entered and ' +
                'calculating the management indicators.',
              'Ensuring traceability: keeping the history of actions carried ' +
                'out in the app.',
              'Ensuring security: protecting accounts and data against ' +
                'unauthorised access.',
              'Contacting you: answering your requests and sending you the ' +
                'information needed to run the service.',
            ],
          },
          {
            kind: 'text',
            text:
              'Your data is not sold or rented to third parties for ' +
              'commercial purposes.',
          },
        ],
      },
      {
        title: 'Data separation',
        blocks: [
          { kind: 'text', text: 'Wousson is a multi-tenant service.' },
          {
            kind: 'text',
            text:
              'Each organisation’s data is kept separate from that of other ' +
              'organisations. Access to data is controlled at the database ' +
              'level, not only at the interface level.',
          },
          {
            kind: 'text',
            text:
              'The Badiar Tech team has no direct access to customers’ farm ' +
              'data in the normal running of the service.',
          },
        ],
      },
      {
        title: 'Traceability',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson keeps certain information about the actions carried ' +
              'out by users so that activity can be traced.',
          },
          {
            kind: 'text',
            text:
              'For example, when a collection is entered by a user, that ' +
              'action may remain associated with their identity even after ' +
              'they leave the organisation.',
          },
          {
            kind: 'text',
            text:
              'This retention is needed to keep a reliable history of the ' +
              'operations carried out on a farm.',
          },
        ],
      },
      {
        title: 'Technical service providers',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson uses technical service providers needed to run the ' +
              'service, in particular for:',
          },
          {
            kind: 'list',
            items: [
              'hosting',
              'the database',
              'authentication',
              'storage',
              'sending emails',
              'subscription payments',
              'transcribing voice messages',
            ],
          },
          {
            kind: 'text',
            text:
              'Subscriptions are paid to Paddle.com, the official reseller ' +
              '(Merchant of Record) of Wousson. Paddle collects and ' +
              'processes billing and payment data: name, email address, ' +
              'country, billing address, VAT number where applicable and ' +
              'payment method. Wousson never receives or stores any card ' +
              'number. Paddle only sends us what is needed to follow the ' +
              'subscription: its status, plan, dates and invoices.',
          },
          {
            kind: 'link',
            text: 'Paddle processes this data under its own policy:',
            label: 'Paddle privacy policy',
            href: 'https://www.paddle.com/legal/privacy',
          },
          {
            kind: 'text',
            text:
              'These providers may process certain data only as part of the ' +
              'services needed to run Wousson.',
          },
        ],
      },
      {
        title: 'Conversations with the WhatsApp assistant',
        blocks: [
          {
            kind: 'text',
            text:
              'When you write to the Wousson WhatsApp assistant, your ' +
              'messages, its replies and your phone number are kept for at ' +
              'most 90 days after your last message, then deleted. If your ' +
              'number is linked to a Wousson account, these conversations ' +
              'are also deleted with the account.',
          },
          {
            kind: 'text',
            text:
              'When you ask to speak to the team, your request and your ' +
              'latest messages are sent to it by email, through our email ' +
              'provider, Brevo.',
          },
        ],
      },
      {
        title: 'Voice messages sent to the WhatsApp assistant',
        blocks: [
          {
            kind: 'text',
            text:
              'When your number is linked to a Wousson account, you can ' +
              'dictate an entry as a voice message. This message is ' +
              'transcribed into text by a transcription subprocessor: ' +
              'OpenAI, with its Whisper service, or where applicable a ' +
              'provider offering a compatible transcription service. Voice ' +
              'messages from a number that is not linked to any account are ' +
              'not sent to it.',
          },
          {
            kind: 'text',
            text:
              'This subprocessor only receives the recording of your voice. ' +
              'It receives neither your phone number, nor your name, nor ' +
              'any other information from your account.',
          },
          {
            kind: 'text',
            text:
              'Wousson does not keep the audio recording: it is processed ' +
              'in memory, for the time of the transcription, and is never ' +
              'stored. Only the transcription is kept, while you confirm the ' +
              'entry. It is deleted as soon as you reply. Without a reply, ' +
              'it expires after 30 minutes and can no longer be used, then ' +
              'it is deleted the next time the assistant runs. ' +
              'Nothing is saved without your confirmation with YES.',
          },
          {
            kind: 'text',
            text:
              'The transcription provider does not keep the recording ' +
              'beyond what its contract provides. It may process the data ' +
              'outside the European Union; this transfer is governed by the ' +
              'contractual safeguards agreed with it.',
          },
        ],
      },
      {
        title: 'Security',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech implements technical measures designed to ' +
              'protect data against unauthorised access, loss, alteration or ' +
              'disclosure.',
          },
          {
            kind: 'text',
            text:
              'Access is controlled according to users’ roles and ' +
              'permissions.',
          },
        ],
      },
      {
        title: 'Retention',
        blocks: [
          {
            kind: 'text',
            text:
              'Data is kept for as long as needed to run the service and ' +
              'manage the organisation.',
          },
          {
            kind: 'text',
            text:
              'Some history data may be kept longer when it is needed to ' +
              'trace the operations carried out in Wousson.',
          },
        ],
      },
      {
        title: 'Your rights',
        blocks: [
          {
            kind: 'text',
            text:
              'You can contact us to request access to the personal data ' +
              'concerning you, or its correction when it is inaccurate.',
          },
          {
            kind: 'text',
            text:
              'Under the conditions set out by the applicable regulations, ' +
              'you may also request the deletion of certain data.',
          },
          {
            kind: 'text',
            text: `To exercise your rights: ${CONTACT}`,
          },
        ],
      },
      {
        title: 'Changes to this policy',
        blocks: [
          {
            kind: 'text',
            text:
              'This policy may change as Wousson, our services or the ' +
              'applicable regulations evolve.',
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'conditions-generales',
    title: 'Terms of use',
    updated: UPDATED_BILLING,
    intro:
      'These terms govern access to Wousson and the use of its features. ' +
      'They also set out the responsibilities of Badiar Tech and those of ' +
      'the organisations and users of the service.',
    articles: [
      {
        title: 'Purpose',
        blocks: [
          {
            kind: 'text',
            text:
              'These terms of use define how Wousson, a service published by ' +
              'Badiar Tech, whose registered office is in Koundara, Republic ' +
              'of Guinea, may be accessed and used.',
          },
          {
            kind: 'text',
            text: 'Any person using Wousson is referred to as a “user”.',
          },
        ],
      },
      {
        title: 'Acceptance',
        blocks: [
          {
            kind: 'text',
            text:
              'Creating an account or using Wousson means accepting these ' +
              'terms.',
          },
          {
            kind: 'text',
            text:
              'If you do not accept these terms, you must not use the ' +
              'service.',
          },
        ],
      },
      {
        title: 'Access to the service',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson can be accessed from compatible devices and ' +
              'browsers. Using the service requires an Internet connection.',
          },
          {
            kind: 'text',
            text:
              'The cost of Internet access and of the equipment used is borne ' +
              'by the user.',
          },
          {
            kind: 'text',
            text:
              'Badiar Tech may temporarily interrupt the service for ' +
              'maintenance, in the event of a technical failure or for any ' +
              'other reason beyond its control.',
          },
        ],
      },
      {
        title: 'Features',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson is a management solution for poultry farmers and ' +
              'poultry farm managers.',
          },
          {
            kind: 'text',
            text:
              'Depending on their role and the permissions granted to them, ' +
              'users may in particular:',
          },
          {
            kind: 'list',
            items: [
              'manage one or more farms',
              'follow the flock',
              'record egg production',
              'record deaths',
              'track feed',
              'record sales',
              'record expenses',
              'consult management indicators',
              'manage the users of their organisation',
            ],
          },
          {
            kind: 'text',
            text: 'Wousson’s features may change as the service is developed.',
          },
        ],
      },
      {
        title: 'User account',
        blocks: [
          {
            kind: 'text',
            text:
              'Some features require creating an account. Users must ' +
              'provide accurate information and keep it up to date.',
          },
          {
            kind: 'text',
            text:
              'Sign-in credentials are personal. Users must take the ' +
              'necessary steps to prevent their use by an unauthorised ' +
              'person.',
          },
        ],
      },
      {
        title: 'Organisations and permissions',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson allows several users of the same organisation to use ' +
              'the service with different permissions.',
          },
          {
            kind: 'text',
            text:
              'The organisation is responsible for the users it gives access ' +
              'to and for the permissions granted to them.',
          },
          {
            kind: 'text',
            text:
              'Users must not attempt to access the data of an organisation ' +
              'or a farm they are not authorised to access.',
          },
        ],
      },
      {
        title: 'Data entered',
        blocks: [
          {
            kind: 'text',
            text:
              'Farm data is entered by organisations and their users. The ' +
              'organisation remains responsible for the accuracy of the ' +
              'information it enters in Wousson.',
          },
          {
            kind: 'text',
            text:
              'Wousson uses this data to provide its features and calculate ' +
              'the indicators shown in the app.',
          },
          {
            kind: 'text',
            text:
              'The indicators provided by Wousson are management aids and do ' +
              'not replace the user’s own judgement.',
          },
        ],
      },
      {
        title: 'Prohibited use',
        blocks: [
          { kind: 'text', text: 'In particular, it is prohibited to:' },
          {
            kind: 'list',
            items: [
              'use Wousson for an illegal activity',
              'attempt to access the data of another user or another ' +
                'organisation',
              'circumvent the security mechanisms',
              'use another user’s account without permission',
              'deliberately introduce malicious data',
              'deliberately disrupt the running of the service',
              'copy or reproduce the Wousson software without permission',
            ],
          },
        ],
      },
      {
        title: 'Payment and invoicing',
        blocks: [
          {
            kind: 'text',
            text:
              'Orders are processed by Paddle.com, the official reseller ' +
              '(Merchant of Record) of Wousson. Paddle collects payment, ' +
              'issues invoices, calculates and remits VAT, and handles ' +
              'refunds. Customer service for payments is provided by ' +
              `Paddle; for any other question, write to ${CONTACT}.`,
          },
          {
            kind: 'link',
            text: 'The purchase is also subject to Paddle’s terms:',
            label: 'Paddle checkout buyer terms',
            href: PADDLE_BUYER_TERMS,
          },
        ],
      },
      {
        title: 'Prices, trial and renewal',
        blocks: [
          {
            kind: 'list',
            items: [
              'Monthly plan: €22 excl. VAT per month.',
              'Annual plan: €220 excl. VAT per year, two months free.',
              'Applicable VAT is calculated according to the customer’s ' +
                'country at the time of payment.',
              'Every organisation that creates its account gets a ' +
                'fourteen-day free trial, with no card. When the trial ends, ' +
                'data entry is suspended until a subscription is taken out; ' +
                'the data stays readable.',
              'The subscription has no commitment. It renews automatically ' +
                'at the end of each period, monthly or annual, by charging ' +
                'the saved payment method.',
              'The subscription can be cancelled at any time from the ' +
                'customer area. Cancellation takes effect at the end of the ' +
                'current period, already paid.',
              'If a payment fails, full access is kept for seven days; ' +
                'after that, the data stays readable but data entry is ' +
                'suspended until payment.',
            ],
          },
          {
            kind: 'link',
            text: 'Refund conditions are set out in our',
            label: 'refund policy',
            href: REFUND_PATH,
          },
        ],
      },
      {
        title: 'Availability',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech makes reasonable efforts to keep Wousson ' +
              'available. However, permanent availability cannot be ' +
              'guaranteed.',
          },
          {
            kind: 'text',
            text:
              'The service may in particular be temporarily unavailable ' +
              'because of maintenance, a technical failure, a connection ' +
              'outage or a problem affecting a service provider.',
          },
        ],
      },
      {
        title: 'Intellectual property',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson, its name, logo, software, interface, documentation ' +
              'and content are protected by the applicable intellectual ' +
              'property rules. They belong to Badiar Tech or to their ' +
              'respective owners.',
          },
          {
            kind: 'text',
            text:
              'Using Wousson does not transfer any intellectual property ' +
              'right to the user.',
          },
        ],
      },
      {
        title: 'Liability',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech makes reasonable efforts to ensure the service ' +
              'works properly.',
          },
          {
            kind: 'text',
            text:
              'The organisation remains responsible for the data it enters ' +
              'and for the decisions made on the basis of the information ' +
              'and indicators shown in Wousson. Badiar Tech cannot be held ' +
              'liable for agricultural, commercial or financial decisions ' +
              'made on the basis of the service.',
          },
          {
            kind: 'text',
            text:
              'This limitation does not apply where the law provides for a ' +
              'liability that cannot be excluded.',
          },
        ],
      },
      {
        title: 'Personal data',
        blocks: [
          {
            kind: 'text',
            text:
              'The processing of personal data used in Wousson is described ' +
              'in our privacy policy, which forms an integral part of these ' +
              'terms.',
          },
        ],
      },
      {
        title: 'Changes to the terms',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech may change these terms to reflect changes in ' +
              'Wousson or in regulations. The version published on the ' +
              'website is the version in force.',
          },
        ],
      },
      {
        title: 'Suspension and termination',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech may suspend or terminate an account in the event ' +
              'of a serious or repeated breach of these terms, fraudulent use ' +
              'of the service or a significant risk to the security of ' +
              'Wousson.',
          },
          {
            kind: 'text',
            text:
              'The organisation may stop using the service under the terms ' +
              'that apply to its subscription. The processing of data after ' +
              'the service ends is governed by our privacy policy.',
          },
        ],
      },
      {
        title: 'Governing law and disputes',
        blocks: [
          {
            kind: 'text',
            text:
              'As Badiar Tech is established in the Republic of Guinea, ' +
              'these terms are governed by the law applicable in the ' +
              'Republic of Guinea.',
          },
          {
            kind: 'text',
            text:
              'In the event of a dispute, the parties will first seek an ' +
              'amicable solution. Failing an amicable agreement, the dispute ' +
              'will be brought before the competent courts in accordance ' +
              'with the applicable law.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              'For any question about these terms: Badiar Tech, Koundara, ' +
              `Republic of Guinea, ${CONTACT}`,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'remboursement',
    title: 'Refund policy',
    updated: UPDATED_BILLING,
    intro:
      'This page explains when and how a Wousson subscription payment can ' +
      'be refunded.',
    articles: [
      {
        title: 'Who refunds',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson subscriptions are sold by Paddle.com, the official ' +
              'reseller (Merchant of Record). Refunds are processed by ' +
              'Paddle, to the payment method used for the purchase.',
          },
        ],
      },
      {
        title: 'Right of withdrawal',
        blocks: [
          {
            kind: 'text',
            text:
              'If you are a consumer, you have fourteen days from the ' +
              'subscription to withdraw, without giving any reason.',
          },
        ],
      },
      {
        title: 'Refund within fourteen days',
        blocks: [
          {
            kind: 'text',
            text:
              'Any customer can ask for a payment to be refunded within ' +
              `fourteen days of it. Write to ${CONTACT}, stating the ` +
              'organisation and the payment date. The refund is made by ' +
              'Paddle to the original payment method; how long it takes to ' +
              'appear depends on your bank.',
          },
        ],
      },
      {
        title: 'After fourteen days',
        blocks: [
          {
            kind: 'text',
            text:
              'After that period, a payment is no longer refunded. You can ' +
              'cancel at any time from the customer area: cancellation ' +
              'takes effect at the end of the current period, and no ' +
              'prorated refund is given for the remaining period.',
          },
          {
            kind: 'text',
            text:
              'After cancellation, your data stays readable; only data ' +
              'entry is suspended.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              `For any refund request: ${CONTACT}, or ${PHONE_DISPLAY} by ` +
              'phone or WhatsApp.',
          },
          {
            kind: 'link',
            text: 'See also the',
            label: 'Paddle checkout buyer terms',
            href: PADDLE_BUYER_TERMS,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'cookies',
    title: 'Cookie policy',
    updated: UPDATED,
    intro:
      'Wousson only uses the cookies and storage mechanisms needed for its ' +
      'services to work.',
    articles: [
      {
        title: 'Public website',
        blocks: [
          {
            kind: 'text',
            text:
              'The Wousson public website does not currently set any cookie ' +
              'for advertising or audience measurement.',
          },
          {
            kind: 'text',
            text:
              'The public pages can therefore be browsed without accepting ' +
              'advertising or analytics cookies.',
          },
        ],
      },
      {
        title: 'Wousson app',
        blocks: [
          {
            kind: 'text',
            text:
              'The Wousson app may use local storage that is strictly ' +
              'necessary to keep the signed-in session and for the app to ' +
              'work properly.',
          },
          {
            kind: 'text',
            text:
              'These mechanisms are not used to track your activity for ' +
              'advertising purposes.',
          },
        ],
      },
      {
        title: 'Third-party services',
        blocks: [
          {
            kind: 'text',
            text:
              'Some technical services used by Wousson may use their own ' +
              'technical mechanisms needed for them to work.',
          },
          {
            kind: 'text',
            text:
              'These mechanisms are subject to the terms and privacy ' +
              'policies of the providers concerned.',
          },
        ],
      },
      {
        title: 'Changes',
        blocks: [
          {
            kind: 'text',
            text:
              'This policy may change if new services or tools that require ' +
              'cookies are added to Wousson. Any significant change will be ' +
              'reflected on this page.',
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'suppression-de-compte',
    title: 'Deleting your account and data',
    updated: '2026-11-14',
    intro:
      'This page explains how to delete a Wousson account or a whole ' +
      'organisation, from the app or without it, and what happens to the ' +
      'data.',
    articles: [
      {
        title: 'Deleting your account from the app',
        blocks: [
          {
            kind: 'text',
            text:
              'Any member of an organisation can delete their own account ' +
              'in the Wousson app, published by Badiar Tech.',
          },
          {
            kind: 'list',
            items: [
              'Open Settings, then Security.',
              'Choose “Delete my account”.',
              'Confirm with your password.',
            ],
          },
          {
            kind: 'text',
            text:
              'Deletion is immediate and cannot be undone. You are signed ' +
              'out and can no longer sign in with this account.',
          },
          {
            kind: 'text',
            text:
              'The last active supervisor of an organisation cannot delete ' +
              'their account alone: they first appoint another supervisor, ' +
              'or request the deletion of the organisation.',
          },
        ],
      },
      {
        title: 'Deleting an organisation and all its data',
        blocks: [
          {
            kind: 'text',
            text:
              'The supervisor of an organisation can request the deletion ' +
              'of the whole organisation.',
          },
          {
            kind: 'list',
            items: [
              'Open Settings, then Farm settings.',
              'Choose “Delete the organisation”, then “Request deletion”.',
              'Confirm with your password.',
            ],
          },
          {
            kind: 'text',
            text:
              'The request can be cancelled for 30 days, in the same place. ' +
              'All members are informed by a banner in the app. After that ' +
              'period, the Wousson team carries out the deletion.',
          },
        ],
      },
      {
        title: 'Requesting deletion without the app',
        blocks: [
          {
            kind: 'text',
            text:
              'If you no longer have access to the app, or if your account ' +
              `is not attached to any organisation, write to ${CONTACT} ` +
              'from the email address of the account, stating whether the ' +
              'request concerns your account or the organisation.',
          },
          {
            kind: 'text',
            text:
              'We check that the request comes from the account holder ' +
              'before acting on it. Only the supervisor of an organisation ' +
              'can request its deletion.',
          },
        ],
      },
      {
        title: 'Data that is deleted',
        blocks: [
          { kind: 'text', text: 'When you delete your account:' },
          {
            kind: 'list',
            items: [
              'your email address and password are destroyed;',
              'your sessions are closed on all your devices;',
              'your phone number and photo are erased;',
              'your membership of the organisation is removed.',
            ],
          },
          { kind: 'text', text: 'When an organisation is deleted:' },
          {
            kind: 'list',
            items: [
              'its farms and all the entries they hold are erased: flock, ' +
                'collections, stock, sales, expenses, payments and ' +
                'supporting documents;',
              'the accounts of its members are deleted, except those that ' +
                'also belong to another organisation;',
              'its subscription and the history of its subscription ' +
                'payments are erased.',
            ],
          },
        ],
      },
      {
        title: 'Data that is kept',
        blocks: [
          {
            kind: 'text',
            text:
              'When you delete your account alone, your name remains shown ' +
              'on the entries you made. These records belong to the ' +
              'organisation, which must be able to know who recorded what. ' +
              'They are erased if the organisation is deleted in turn.',
          },
          {
            kind: 'text',
            text:
              'When an organisation is deleted, Wousson keeps a record of ' +
              'the deletion: its date, the identity of the organisation ' +
              '(its name, legal details and contact details) and the number ' +
              'of farms and members it had. No entry is kept in it.',
          },
          {
            kind: 'text',
            text:
              'A deleted email address can be used to create a new ' +
              'account. That account does not recover any data from the ' +
              'old one.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              'For any question about deleting an account or data: ' +
              `${CONTACT}`,
          },
        ],
      },
    ],
  },
];
