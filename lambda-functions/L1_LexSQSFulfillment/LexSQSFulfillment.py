import json
import datetime
import boto3
import uuid

# Configuration
ALLOWED_CITIES = ['manhattan']
sqs = boto3.client('sqs')

def validate_booking(slots):
    # 1. Validate Location
    if slots.get('City') and slots['City'].get('value'):
        user_city = slots['City']['value']['interpretedValue'].lower()
        if user_city not in ALLOWED_CITIES:
            return {
                'isValid': False,
                'violatedSlot': 'City',
                'message': f"Sorry, we only have restaurants in {', '.join(ALLOWED_CITIES).title()}. Which one would you like?"
            }

    # 2. Validate Date
    if slots.get('Date') and slots['Date'].get('value'):
        booking_date_str = slots['Date']['value']['interpretedValue']
        booking_date = datetime.datetime.strptime(booking_date_str, '%Y-%m-%d').date()
        if booking_date < datetime.date.today():
            return {
                'isValid': False,
                'violatedSlot': 'Date',
                'message': 'We cannot book for a past date. Please pick a future date.'
            }

    # 3. Validate Guest Count
    if slots.get('HeadCount') and slots['HeadCount'].get('value'):
        count = int(slots['HeadCount']['value']['interpretedValue'])
        if count <= 0 or count > 10:
            return {
                'isValid': False,
                'violatedSlot': 'HeadCount',
                'message': 'We can only accommodate 1 to 10 guests. How many people are in your party?'
            }

    return {'isValid': True}

def lambda_handler(event, context):

    print("Event:", event)
    intent = event["sessionState"]["intent"]

    intent_name = event['sessionState']['intent']['name']
    slots = event['sessionState']['intent']['slots']
    source = event['invocationSource'] 
    
    if source == 'DialogCodeHook':
        if intent_name == 'Greeting':
            return {
                "sessionState": {
                    "dialogAction": {"type": "Close"},
                    "intent": {"name": intent_name, "slots": slots, "state": "Fulfilled"}
                },
                "messages": [{"contentType": "PlainText", "content": "Hi there, how can I help?"}]
            }

        if intent_name == 'ThankYou':
            return {
                "sessionState": {
                    "dialogAction": {"type": "Close"},
                    "intent": {"name": intent_name, "slots": slots, "state": "Fulfilled"}
                },
                "messages": [{"contentType": "PlainText", "content": "You're welcome! Have a great day."}]
            }

        validation_result = validate_booking(slots)

        if not validation_result['isValid']:
            return {
                "sessionState": {
                    "dialogAction": {
                        "slotToElicit": validation_result['violatedSlot'],
                        "type": "ElicitSlot"
                    },
                    "intent": {"name": intent_name, "slots": slots}
                },
                "messages": [{"contentType": "PlainText", "content": validation_result['message']}]
            }

        return {
            "sessionState": {
                "dialogAction": {"type": "Delegate"},
                "intent": {"name": intent_name, "slots": slots}
            }
        }

    if source == 'FulfillmentCodeHook':
        # call SQS to add request in the queue
        url_sqs = '${queue_url}'

        try:
            response = sqs.send_message(
                QueueUrl=url_sqs,
                MessageBody=json.dumps({
                    'Cuisine': slots['Cuisine']['value']['interpretedValue'],
                    'Location': slots['City']['value']['interpretedValue'],
                    'Time': slots['Time']['value']['interpretedValue'],
                    'HeadCount': slots['HeadCount']['value']['interpretedValue'],
                    'Date': slots['Date']['value']['interpretedValue'],
                    'Email': slots['Email']['value']['interpretedValue'],
                }),
                MessageGroupId='email_queue',
                MessageDeduplicationId=str(uuid.uuid4())
            )
            print(f'Message sent. Response: {response}')
        except Exception as e:
            print(f"Error sending to SQS: {e}")
            return {
                "sessionState": {
                    "dialogAction": {
                        "type": "Close"
                    },
                    "intent": {
                        **intent,
                        "state": "Failed"
                    }
                },
            }
            
        return {
            "sessionState": {
                "dialogAction": {
                    "type": "Close"
                },
                "intent": {
                    **intent,
                    "state": "Fulfilled"
                }
            },
            "messages": [{"contentType": "PlainText", "content": "You're all set. Expect my suggestions shortly! Have a good day."}]
        }